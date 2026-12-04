# game_logic.rb - the rules of Alchemist's Apothecary.
# Nothing in this file uses Gosu, so the rules can be reused and tested
# without opening a window. alchemist.rb draws the game and calls these routines.

ORDER_LIMIT = 6                 # two orders in each of the three levels
STARTING_GOLD = 100
WIN_SCORE = 80
PERFECT_BONUS = 15
TIMERS = [0, 60, 30]            # seconds per order for levels 1-3 (0 = no timer)
PROPERTY_NAMES = ['Heat', 'Calm', 'Energy', 'Bitterness']
DATA_FOLDER = File.expand_path('..', __dir__)

module Mood
  HAPPY = 0
  SATISFIED = 1
  DISAPPOINTED = 2
end

# ---------------- RECORDS ----------------
class Ingredient
  attr_accessor :name, :properties, :colour, :cost, :unlock
end

class Customer
  attr_accessor :name, :request, :targets, :payment, :unlock, :level, :image
end

class Potion
  attr_accessor :properties, :colour
end

class OrderResult
  attr_accessor :customer_name, :score, :mood, :payment, :timed_out
end

class Player
  attr_accessor :gold, :reputation, :inventory
end

# All the data for one game, so nothing needs to be global.
class GameData
  attr_accessor :ingredients, :customers, :player, :customer, :cauldron, :history, :message
end

# ---------------- LOADING THE DATA FILES ----------------
# Each file starts with the number of records, then one field per line.
def read_line(file)
  line = file.gets
  abort('A data file is incomplete.') if line.nil?
  return line.chomp
end

def read_numbers(file, amount)
  numbers = []
  amount.times { numbers << read_line(file).to_i }
  return numbers
end

def read_ingredient(file)
  item = Ingredient.new
  item.name = read_line(file)
  item.properties = read_numbers(file, 4)
  item.colour = read_numbers(file, 3)
  item.cost = read_line(file).to_i
  item.unlock = read_line(file).to_i
  return item
end

def read_customer(file)
  customer = Customer.new
  customer.name = read_line(file)
  customer.request = read_line(file)
  customer.targets = read_numbers(file, 4)
  customer.payment = read_line(file).to_i
  customer.unlock = read_line(file).to_i
  customer.level = read_line(file).to_i
  customer.image = read_line(file)
  return customer
end

# record_type decides which reader is used, so one loader handles both files.
def load_records(filename, record_type)
  records = []
  File.open(File.join(DATA_FOLDER, filename)) do |file|
    count = read_line(file).to_i
    index = 0
    while index < count
      if record_type == :ingredient
        records << read_ingredient(file)
      else
        records << read_customer(file)
      end
      index += 1
    end
  end
  return records
end

# ---------------- STARTING A GAME AND AN ORDER ----------------
def new_game
  game = GameData.new
  game.ingredients = load_records('ingredients.txt', :ingredient)
  game.customers = load_records('customers.txt', :customer)
  game.player = Player.new
  game.player.gold = STARTING_GOLD
  game.player.reputation = 0
  # Two of each starter ingredient; locked ingredients start at zero.
  game.player.inventory = game.ingredients.map { |item| item.unlock == 0 ? 2 : 0 }
  game.history = []
  start_order(game)
  return game
end

# Orders 1-2 are level 1, orders 3-4 level 2 and orders 5-6 level 3.
def level_for(served)
  return [served / 2 + 1, 3].min
end

def min_ingredients(level)
  return level + 1
end

# Picks a customer for this level, preferring one not served yet this game.
def choose_customer(customers, reputation, level, history)
  pool = customers.select { |c| c.level == level && c.unlock <= reputation }
  served_names = history.map { |order| order.customer_name }
  fresh = pool.reject { |c| served_names.include?(c.name) }
  fresh = pool if fresh.empty?
  return fresh.sample
end

def start_order(game)
  level = level_for(game.history.length)
  game.customer = choose_customer(game.customers, game.player.reputation, level, game.history)
  game.cauldron = []
  game.message = "#{game.customer.name} has arrived."
end

# ---------------- SHOP AND CAULDRON ----------------
# inventory is an Array, so this method changes the player's real stock
# (pass by reference). index and amount are Integers, so the method gets a
# copy of their values and cannot change the caller's variables (pass by value).
def change_stock(inventory, index, amount)
  inventory[index] += amount
end

def buy_ingredient(game, index)
  item = game.ingredients[index]
  if game.player.reputation < item.unlock
    game.message = "Locked until reputation #{item.unlock}."
    return false
  elsif game.player.gold < item.cost
    game.message = 'Not enough gold.'
    return false
  end
  game.player.gold -= item.cost
  change_stock(game.player.inventory, index, 1)
  game.message = "Bought #{item.name}."
  return true
end

def add_to_cauldron(game, index)
  if game.player.inventory[index] <= 0
    game.message = 'Out of stock! Visit the shop.'
    return false
  end
  change_stock(game.player.inventory, index, -1)
  game.cauldron << index
  game.message = "Added #{game.ingredients[index].name}."
  return true
end

def clear_cauldron(game)
  game.cauldron.each { |index| change_stock(game.player.inventory, index, 1) }
  game.cauldron = []
  game.message = 'Ingredients returned to your stock.'
end

# Averages a list of equal-length number arrays column by column.
def average_columns(rows)
  totals = Array.new(rows[0].length, 0)
  rows.each do |row|
    row.each_with_index { |value, column| totals[column] += value }
  end
  return totals.map { |total| (total.to_f / rows.length).round }
end

# The potion's properties and colour are the averages of its ingredients.
def mix_potion(ingredients, cauldron)
  potion = Potion.new
  if cauldron.empty?
    potion.properties = [0, 0, 0, 0]
    potion.colour = [45, 45, 55]
  else
    potion.properties = average_columns(cauldron.map { |i| ingredients[i].properties })
    potion.colour = average_columns(cauldron.map { |i| ingredients[i].colour })
  end
  return potion
end

# ---------------- SCORING ----------------
def match_score(properties, targets)
  difference = 0
  index = 0
  while index < targets.length
    difference += (properties[index] - targets[index]).abs
    index += 1
  end
  return [(100 - difference * 2.5).round, 0].max
end

def mood_for(score)
  if score >= 80
    return Mood::HAPPY
  elsif score >= 50
    return Mood::SATISFIED
  else
    return Mood::DISAPPOINTED
  end
end

def mood_name(mood)
  return ['HAPPY', 'SATISFIED', 'DISAPPOINTED'][mood]
end

def stars_for(mood)
  return 3 - mood
end

def payment_for(score, base_payment)
  bonus = 0
  bonus = PERFECT_BONUS if score == 100
  return (base_payment * score / 100.0).round + bonus
end

def reputation_change(mood)
  return [1, 0, -1][mood]
end

def average_score(history)
  return 0 if history.empty?
  total = 0
  history.each { |order| total += order.score }
  return (total.to_f / history.length).round
end

def game_over?(game)
  return game.history.length >= ORDER_LIMIT
end

# Checks the recipe, then scores it, pays the player and records the order.
# Returns the OrderResult, or nil if the potion cannot be served yet.
def serve_potion(game, timed_out)
  needed = min_ingredients(level_for(game.history.length))
  if !timed_out && game.cauldron.length < needed
    game.message = "Use at least #{needed} ingredients."
    return nil
  end
  potion = mix_potion(game.ingredients, game.cauldron)
  result = OrderResult.new
  result.customer_name = game.customer.name
  result.timed_out = timed_out
  result.score = timed_out ? 0 : match_score(potion.properties, game.customer.targets)
  result.mood = mood_for(result.score)
  result.payment = payment_for(result.score, game.customer.payment)
  game.player.gold += result.payment
  game.player.reputation = [game.player.reputation + reputation_change(result.mood), 0].max
  game.history << result
  game.cauldron = []
  game.message = timed_out ? 'Time ran out! The customer left.' : 'Potion served!'
  return result
end

# ---------------- BEST SCORE FILE ----------------
def best_score_path
  return File.join(DATA_FOLDER, 'high_score.txt')
end

def load_best_score
  return 0 unless File.exist?(best_score_path)
  return File.read(best_score_path).to_i
end

def save_best_score(score)
  File.write(best_score_path, "#{score}\n")
end
