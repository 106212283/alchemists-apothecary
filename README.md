# Alchemist's Apothecary

COS10009 Introduction to Programming custom program by Amani Abdelrahim Elsayed.
A potion-brewing game in Ruby and Gosu. Buy ingredients, mix them to match each
customer's Heat, Calm, Energy and Bitterness targets, and serve six customers
(two per level) with an average score of 80% or more to win.

## Run

```
gem install gosu
ruby alchemist.rb
ruby tests/test_game.rb
```

Click to play. Esc quits.

## Files

| Path | What it is |
|---|---|
| `alchemist.rb` | Gosu window: loads media, draws the screens, handles clicks |
| `lib/game_logic.rb` | Records, data loading and all game rules (no Gosu code) |
| `tests/test_game.rb` | 22 automated checks of the game rules |
| `ingredients.txt`, `customers.txt` | Game data (count first, then one field per line) |
| `assets/`, `sounds/` | Images, font, sound effects, music and 14 voice clips |

## Credits

Character art, backgrounds and the Clash Bold font are adapted from Supercell's
Clash Royale and are used only for this private university assignment. This is
not an official Supercell product. Voice clips were recorded for this project.
