require 'gosu'
require_relative 'lib/game_logic'
# Alchemist's Apothecary - COS10009 Introduction to Programming custom program
# Amani Abdelrahim Elsayed
# This file is the Gosu window. It loads the pictures and sounds, draws each
# screen and turns mouse clicks into calls to the rules in lib/game_logic.rb.

module Screen
  MENU = 0
  HOW_TO_PLAY = 1
  SHOP = 2
  BREWING = 3
  RESULTS = 4
end

WHITE = Gosu::Color::WHITE
GOLD = Gosu::Color.rgb(255, 210, 121)
PANEL = Gosu::Color.rgba(9, 18, 34, 220)
GREY = Gosu::Color.rgb(68, 77, 96)
BLUE = Gosu::Color.rgb(42, 87, 154)
GREEN = Gosu::Color.rgb(26, 111, 87)
PURPLE = Gosu::Color.rgb(98, 66, 153)
LIGHT_GREEN = Gosu::Color.rgb(134, 235, 171)

# Each button's [x, y, width, height] is stored once, so drawing a button and
# checking a click on it always use the same rectangle.
BUTTONS = {
  play: [435, 406, 330, 62], how_to: [435, 488, 330, 62], quit: [435, 570, 330, 62],
  back: [400, 654, 400, 54], brew: [334, 648, 394, 54],
  clear: [308, 633, 130, 60], shop: [452, 633, 130, 60], serve: [596, 633, 154, 60],
  next: [390, 636, 420, 60], play_again: [350, 636, 240, 60], menu: [610, 636, 240, 60]
}

class AlchemistApp < Gosu::Window
  def initialize
    super(1200, 800)
    self.caption = "Alchemist's Apothecary"
    font_path = File.join(__dir__, 'assets', 'fonts', 'Clash_Bold.otf')
    @fonts = [18, 22, 28, 42, 70].map { |size| Gosu::Font.new(size, name: font_path) }
    @best = load_best_score
    reset_game
    load_media
    @music.play(true)
  end

  def needs_cursor?
    true
  end

  # ---------------- MEDIA ----------------
  def image(folder, file)
    Gosu::Image.new(File.join(__dir__, 'assets', folder, file))
  end

  def sample(path)
    Gosu::Sample.new(File.join(__dir__, 'sounds', path))
  end

  # Everything is loaded once here, not every frame.
  def load_media
    @backgrounds = ['level1', 'level2', 'level3'].map { |name| image('backgrounds', name + '.jpg') }
    @menu_background = image('backgrounds', 'menu.jpg')
    @shop_background = image('backgrounds', 'shop.jpg')
    @mentors = ['witch', 'night_witch', 'red_wizard'].map { |name| image('characters', name + '.png') }
    @emotes = ['happy_emote', 'wizard', 'angry_wizard'].map { |name| image('characters', name + '.png') }
    @star = image('characters', 'star.png')
    # Hashes let a picture or sound be found by its name.
    @customer_images = {}
    @game.customers.each { |c| @customer_images[c.image] = image('characters', c.image + '.png') }
    @effects = {}
    ['coin', 'splash', 'success', 'error'].each { |name| @effects[name] = sample(name + '.wav') }
    @voices = {}
    Dir.glob(File.join(__dir__, 'sounds', 'voices', '*.wav')).each do |path|
      @voices[File.basename(path, '.wav')] = Gosu::Sample.new(path)
    end
    @music = Gosu::Song.new(File.join(__dir__, 'sounds', 'background.wav'))
    @music.volume = 0.2
  end

  def play_effect(name)
    @effects[name].play(0.45)
  end

  # Plays one guide voice at a time.
  def say(key)
    @voice.stop unless @voice.nil?
    @voice = @voices[key].play(0.9) unless @voices[key].nil?
  end

  # ---------------- GAME FLOW ----------------
  def reset_game
    @voice.stop unless @voice.nil?
    @game = new_game
    @screen = Screen::MENU
    @deadline = nil
  end

  # Level of the order on screen (on the results screen, the order just served).
  def current_level
    served = @game.history.length
    served -= 1 if @screen == Screen::RESULTS
    return level_for(served)
  end

  def start_game
    reset_game
    @screen = Screen::SHOP
    say("welcome_#{@game.customer.image}")
  end

  # The timer starts the first time brewing opens for an order and keeps
  # running if the player goes back to the shop.
  def open_brewing
    @screen = Screen::BREWING
    seconds = TIMERS[current_level - 1]
    @deadline = Gosu.milliseconds + seconds * 1000 if seconds > 0 && @deadline.nil?
    @game.message = 'Mix your potion, then serve it.'
  end

  def seconds_left
    return [(@deadline - Gosu.milliseconds + 999) / 1000, 0].max
  end

  def finish_order(timed_out)
    result = serve_potion(@game, timed_out)
    if result.nil?
      play_effect('error')
      return
    end
    @deadline = nil
    @screen = Screen::RESULTS
    play_effect(timed_out ? 'error' : 'success')
    reaction = ['happy', nil, 'disappointed'][result.mood]
    reaction = 'perfect' if result.score == 100
    say("#{reaction}_#{current_level}") unless reaction.nil?
    if game_over?(@game) && average_score(@game.history) > @best
      @best = average_score(@game.history)
      save_best_score(@best)
    end
  end

  def next_customer
    start_order(@game)
    @screen = Screen::SHOP
    level = current_level
    say("welcome_#{level}") if level != level_for(@game.history.length - 1)
  end

  # Gosu calls update 60 times a second; it serves the order if time runs out.
  def update
    finish_order(true) if !@deadline.nil? && Gosu.milliseconds >= @deadline
  end

  # ---------------- DRAWING HELPERS ----------------
  def label(words, x, y, size = 1, colour = WHITE)
    @fonts[size].draw_text(words.to_s, x, y, 6, 1, 1, colour)
  end

  def centred(words, x, width, y, size = 1, colour = WHITE)
    label(words, x + (width - @fonts[size].text_width(words.to_s)) / 2, y, size, colour)
  end

  # Splits a sentence into lines that fit inside max_width.
  def wrap(words, x, y, max_width, size = 0)
    line = ''
    words.split(' ').each do |word|
      attempt = line.empty? ? word : "#{line} #{word}"
      if @fonts[size].text_width(attempt) > max_width
        label(line, x, y, size)
        y += @fonts[size].height + 5
        line = word
      else
        line = attempt
      end
    end
    label(line, x, y, size)
  end

  def panel(x, y, width, height)
    Gosu.draw_rect(x, y, width, height, GOLD, 2)
    Gosu.draw_rect(x + 2, y + 2, width - 4, height - 4, PANEL, 3)
  end

  def mouse_over?(x, y, width, height)
    mouse_x >= x && mouse_x < x + width && mouse_y >= y && mouse_y < y + height
  end

  def clicked?(name)
    mouse_over?(*BUTTONS[name])
  end

  def button(name, text, colour = BLUE)
    x, y, width, height = BUTTONS[name]
    Gosu.draw_rect(x, y, width, height, mouse_over?(x, y, width, height) ? WHITE : GOLD, 4)
    Gosu.draw_rect(x + 2, y + 2, width - 4, height - 4, colour, 5)
    centred(text, x, width, y + (height - @fonts[1].height) / 2, 1)
  end

  # Scales a picture to fit a box without stretching it.
  def sprite(picture, x, y, width, height)
    scale = [width.to_f / picture.width, height.to_f / picture.height].min
    picture.draw(x + (width - picture.width * scale) / 2, y + (height - picture.height * scale) / 2, 5, scale, scale)
  end

  # Card positions for the shop (tall cards) and brewing screen (short cards).
  def card_box(index, shopping)
    height = shopping ? 106 : 76
    gap = shopping ? 124 : 85
    top = shopping ? 222 : 216
    return [308 + (index % 2) * 222, top + (index / 2) * gap, 214, height]
  end

  def ingredient_card(item, index, shopping)
    x, y, width, height = card_box(index, shopping)
    owned = @game.player.inventory[index]
    available = shopping ? @game.player.reputation >= item.unlock : owned > 0
    Gosu.draw_rect(x, y, width, height, mouse_over?(x, y, width, height) ? WHITE : GOLD, 4)
    Gosu.draw_rect(x + 2, y + 2, width - 4, height - 4, available ? BLUE : GREY, 5)
    centred(item.name, x, width, y + 9, 1)
    label("Owned: #{owned}", x + 12, y + 43, 0)
    return unless shopping
    label(available ? "Buy: #{item.cost} gold" : "Unlock: rep #{item.unlock}", x + 12, y + 76, 0, GOLD)
  end

  # ---------------- SCREENS ----------------
  def draw
    if @screen <= Screen::HOW_TO_PLAY
      background = @menu_background
    elsif @screen == Screen::SHOP
      background = @shop_background
    else
      background = @backgrounds[current_level - 1]
    end
    background.draw(0, 0, 0, 1200.0 / background.width, 800.0 / background.height)
    case @screen
    when Screen::MENU then draw_menu
    when Screen::HOW_TO_PLAY then draw_how_to_play
    when Screen::SHOP then draw_shop
    when Screen::BREWING then draw_brewing
    when Screen::RESULTS then draw_results
    end
  end

  def draw_menu
    panel(255, 80, 690, 650)
    centred("ALCHEMIST'S", 255, 690, 125, 3, GOLD)
    centred('APOTHECARY', 255, 690, 183, 3, GOLD)
    centred('The royal potion workshop', 255, 690, 257, 2)
    sprite(@mentors[0], 20, 330, 230, 350)
    sprite(@mentors[2], 950, 330, 220, 350)
    button(:play, 'Play Game')
    button(:how_to, 'How to Play', PURPLE)
    button(:quit, 'Exit Game', GREY)
    centred("Best average: #{@best}%", 255, 690, 674, 0, GOLD)
  end

  def draw_how_to_play
    panel(205, 120, 790, 608)
    centred('HOW TO PLAY', 205, 790, 149, 3, GOLD)
    lines = ['1. Serve six customers: two in each level.',
             '2. Click ingredients in the shop to buy them.',
             '3. Start brewing and click ingredients to add them.',
             '4. Match Heat, Calm, Energy and Bitterness to the target.',
             '5. Use at least 2, 3 or 4 ingredients depending on the level.',
             '6. Level 2 gives you 60 seconds and level 3 gives you 30.',
             "7. Perfect potions earn +#{PERFECT_BONUS} gold.",
             "8. Finish with an average of #{WIN_SCORE}% or more to win."]
    lines.each_with_index { |line, i| label(line, 248, 245 + i * 48, 0) }
    button(:back, 'Back to Menu', PURPLE)
  end

  # Header, guide and message bar are shared by the shop and brewing screens.
  def draw_header
    panel(18, 18, 1164, 98)
    label("Alchemist's Apothecary", 34, 27, 2, GOLD)
    label("Gold: #{@game.player.gold}", 35, 76, 0, GOLD)
    label("Reputation: #{@game.player.reputation}", 190, 76, 0)
    label("Order: #{[@game.history.length + 1, ORDER_LIMIT].min}/#{ORDER_LIMIT}", 400, 76, 0)
    label("Level #{current_level}: #{['Apprentice', 'Skilled', 'Master'][current_level - 1]}", 590, 76, 0, GOLD)
    label("Time: #{seconds_left}s", 880, 76, 0, GOLD) unless @deadline.nil?
    panel(18, 744, 1164, 40)
    label(@game.message, 35, 752, 0, GOLD)
  end

  def draw_guide
    panel(18, 132, 254, 596)
    centred(['Purple Witch', 'Night Witch', 'Fire Wizard'][current_level - 1], 18, 254, 148, 2, GOLD)
    sprite(@mentors[current_level - 1], 30, 220, 230, 340)
    centred('YOUR GUIDE', 18, 254, 590, 1, GOLD)
  end

  def draw_shop
    draw_header
    draw_guide
    panel(290, 132, 476, 596)
    centred('INGREDIENT SHOP', 290, 476, 155, 2, GOLD)
    @game.ingredients.each_with_index { |item, i| ingredient_card(item, i, true) }
    button(:brew, 'Start / Return to Brewing', GREEN)
    customer = @game.customer
    panel(784, 132, 398, 596)
    centred(customer.name, 784, 398, 152, 2, GOLD)
    sprite(@customer_images[customer.image], 824, 207, 320, 295)
    wrap(customer.request, 806, 526, 354, 1)
    label("Minimum ingredients: #{min_ingredients(current_level)}", 806, 621, 0, GOLD)
    seconds = TIMERS[current_level - 1]
    label(seconds == 0 ? 'No timer' : "Timer: #{seconds} seconds", 806, 653, 0)
  end

  def draw_brewing
    draw_header
    draw_guide
    panel(290, 132, 476, 596)
    centred('BREW YOUR POTION', 290, 476, 150, 2, GOLD)
    @game.ingredients.each_with_index { |item, i| ingredient_card(item, i, false) }
    potion = mix_potion(@game.ingredients, @game.cauldron)
    Gosu.draw_rect(366, 495, 324, 22, Gosu::Color.rgb(*potion.colour), 5)
    label("Ingredients: #{@game.cauldron.length} / #{min_ingredients(current_level)} minimum", 338, 538, 0, GOLD)
    button(:clear, 'Clear', GREY)
    button(:shop, 'Shop', PURPLE)
    button(:serve, 'Serve', GREEN)
    panel(784, 132, 398, 596)
    centred(@game.customer.name, 784, 398, 150, 2, GOLD)
    wrap(@game.customer.request, 806, 205, 345)
    label('Potion', 950, 307, 1, GOLD)
    label('Target', 1060, 307, 1, GOLD)
    PROPERTY_NAMES.each_with_index do |name, i|
      y = 363 + i * 58
      match = potion.properties[i] == @game.customer.targets[i]
      label(name, 810, y, 0)
      label(potion.properties[i], 975, y, 0, match ? LIGHT_GREEN : WHITE)
      label(@game.customer.targets[i], 1085, y, 0, GOLD)
    end
  end

  def draw_results
    result = @game.history.last
    panel(182, 146, 836, 580)
    centred('POTION RESULTS', 182, 836, 172, 3, GOLD)
    centred(result.customer_name, 182, 836, 232, 2)
    centred("#{result.score}%", 182, 836, 286, 4, result.score >= 80 ? LIGHT_GREEN : GOLD)
    status = result.timed_out ? 'TIME EXPIRED' : mood_name(result.mood)
    centred("#{status} - +#{result.payment} gold", 182, 836, 398, 2)
    stars = stars_for(result.mood)
    stars.times { |n| sprite(@star, 600 - stars * 23 + n * 46, 460, 36, 36) }
    sprite(@emotes[result.mood], 830, 420, 170, 200)
    if game_over?(@game)
      average = average_score(@game.history)
      centred(average >= WIN_SCORE ? 'YOU WIN!' : "YOU LOSE - NEED #{WIN_SCORE}%", 182, 836, 520, 2, GOLD)
      centred("Average: #{average}%  |  Best: #{@best}%", 182, 836, 568, 1)
      button(:play_again, 'Play Again', GREEN)
      button(:menu, 'Main Menu', PURPLE)
    else
      centred("Orders served: #{@game.history.length}/#{ORDER_LIMIT}", 182, 836, 539, 1)
      button(:next, 'Next Customer', GREEN)
    end
  end

  # ---------------- INPUT ----------------
  def button_down(id)
    case id
    when Gosu::MS_LEFT then handle_click
    when Gosu::KB_ESCAPE then close
    else super
    end
  end

  # Returns the index of the ingredient card under the mouse, or nil.
  def clicked_card(shopping)
    @game.ingredients.each_index do |index|
      return index if mouse_over?(*card_box(index, shopping))
    end
    return nil
  end

  # Each screen only reacts to its own buttons.
  def handle_click
    case @screen
    when Screen::MENU then menu_click
    when Screen::HOW_TO_PLAY then @screen = Screen::MENU if clicked?(:back)
    when Screen::SHOP then shop_click
    when Screen::BREWING then brewing_click
    when Screen::RESULTS then results_click
    end
  end

  def menu_click
    if clicked?(:play)
      start_game
    elsif clicked?(:how_to)
      @screen = Screen::HOW_TO_PLAY
    elsif clicked?(:quit)
      close
    end
  end

  def shop_click
    card = clicked_card(true)
    if !card.nil?
      play_effect(buy_ingredient(@game, card) ? 'coin' : 'error')
    elsif clicked?(:brew)
      open_brewing
    end
  end

  def brewing_click
    card = clicked_card(false)
    if !card.nil?
      play_effect(add_to_cauldron(@game, card) ? 'splash' : 'error')
    elsif clicked?(:clear)
      clear_cauldron(@game)
    elsif clicked?(:shop)
      @screen = Screen::SHOP
    elsif clicked?(:serve)
      finish_order(false)
    end
  end

  def results_click
    if game_over?(@game)
      start_game if clicked?(:play_again)
      reset_game if clicked?(:menu)
    elsif clicked?(:next)
      next_customer
    end
  end
end

AlchemistApp.new.show
