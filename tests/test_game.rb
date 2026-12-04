# Automated tests for the game rules. Run with: ruby tests/test_game.rb
# game_logic.rb has no Gosu code, so no window or sound card is needed.
require_relative '../lib/game_logic'

# Prints PASS/FAIL and returns 1 for a pass so the caller can count them.
def check(label, condition)
  puts "#{condition ? 'PASS' : 'FAIL'}: #{label}"
  return condition ? 1 : 0
end

def run_tests
  passed = 0
  total = 0
  game = new_game
  results = [
    ['6 ingredients loaded', game.ingredients.length == 6],
    ['10 customers loaded', game.customers.length == 10],
    ['starting gold is 100', game.player.gold == STARTING_GOLD],
    ['two orders per level', (0..5).map { |n| level_for(n) } == [1, 1, 2, 2, 3, 3]],
    ['minimum ingredients 2/3/4', [1, 2, 3].map { |l| min_ingredients(l) } == [2, 3, 4]],
    ['mood boundaries', [mood_for(80), mood_for(79), mood_for(50), mood_for(49)] == [0, 1, 1, 2]],
    ['perfect bonus added', payment_for(100, 30) == 45],
    ['no bonus below 100', payment_for(50, 30) == 15],
    ['score never below zero', match_score([10, 10, 10, 10], [-10, -10, -10, -10]) == 0],
    ['Lavender + Honey is perfect for Goblin', match_score(mix_potion(game.ingredients, [0, 5]).properties, [3, 9, 3, -3]) == 100],
    ['colour is averaged too', mix_potion(game.ingredients, [0, 5]).colour == [195, 138, 135]]
  ]

  game.player.gold = 0
  results << ['cannot buy without gold', !buy_ingredient(game, 0)]
  game.player.gold = 100
  results << ['cannot buy locked Nightshade', !buy_ingredient(game, 4)]
  results << ['buying adds stock', buy_ingredient(game, 0) && game.player.inventory[0] == 3]
  add_to_cauldron(game, 0)
  results << ['adding removes stock', game.player.inventory[0] == 2]
  results << ['one ingredient is not enough', serve_potion(game, false).nil?]
  clear_cauldron(game)
  results << ['clearing returns stock', game.player.inventory[0] == 3 && game.cauldron.empty?]

  add_to_cauldron(game, 0)
  add_to_cauldron(game, 5)
  name = game.customer.name
  result = serve_potion(game, false)
  results << ['valid potion served', !result.nil?]
  results << ['order saved in history', game.history.length == 1 && game.history[0].customer_name == name]

  timed = new_game
  serve_potion(timed, true)
  results << ['timeout scores 0 and pays nothing', timed.history[0].score == 0 && timed.history[0].payment == 0]

  # Play 200 random games to check a customer is always available.
  always_customer = true
  200.times do
    test_game = new_game
    ORDER_LIMIT.times do
      always_customer = false if test_game.customer.nil?
      test_game.player.reputation = rand(0..4)
      serve_potion(test_game, true)
      start_order(test_game) unless game_over?(test_game)
    end
  end
  results << ['every order has a customer', always_customer]
  full = new_game
  5.times { serve_potion(full, true); start_order(full) }
  not_over = !game_over?(full)
  serve_potion(full, true)
  results << ['game ends after exactly 6 orders', not_over && game_over?(full)]

  results.each do |label, condition|
    passed += check(label, condition)
    total += 1
  end
  puts "#{passed}/#{total} tests passed"
end

run_tests
