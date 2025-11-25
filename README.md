Prisoner's Dilemma STX Smart Contract

Overview

This is a Prisoner's Dilemma game implemented as a Clarity smart contract on the Stacks blockchain. Players can create and join games, stake real STX tokens, and make strategic choices (cooperate or defect) to earn payouts based on the classic game-theory payoff matrix.

The contract supports multiple games, enforces fair play, and automatically resolves payouts once both players have made their decisions.

Features

Create a Game: Users can create a new game with a minimum stake of 1 STX.

Join a Game: Another player can join an existing game and match the stake.

Make Choices: Players choose to either cooperate or defect. Choices are private until both players have made their move.

Automatic Resolution: Once both players choose, the game calculates payouts and transfers STX tokens automatically.

Read-Only Queries:

Get game details.

Get game results after completion.

Check if a player has made their choice.

Get the next available game ID.

Constants

CHOICE_COOPERATE: Represents a cooperative choice.

CHOICE_DEFECT: Represents a defecting choice.

MIN_STAKE: Minimum required stake to create a game (1,000,000 microSTX = 1 STX).

Custom error codes like ERR_GAME_NOT_FOUND, ERR_ALREADY_PLAYED, etc.

Data Structures

games (map): Stores game information keyed by game-id.

player1: Creator of the game.

player2: Optional, the joining player.

stake: Amount staked by each player.

player1-choice / player2-choice: Optional, stores the player's choice.

complete: Boolean indicating whether the game has ended.

next-game-id (var): Auto-incrementing ID for new games.

Public Functions

create-game(stake)
Creates a new game with the specified stake. Transfers STX from the creator to the contract.

join-game(game-id)
Join an existing game. Transfers matching stake from the joining player.

make-choice(game-id, choice)
Make a move (cooperate or defect). If both players have chosen, the game automatically resolves and distributes payouts.

Private Functions

calculate-payouts(p1-choice, p2-choice, stake)
Computes STX payouts based on the classic Prisoner's Dilemma payoff:

Both cooperate → each gets 1.5× stake.

Both defect → both get 0.

One defects, one cooperates → defector gets 2× stake, cooperator gets 0.

resolve-game(game-id)
Marks the game as complete and distributes STX payouts according to the players’ choices.

Read-Only Functions

get-game(game-id): Fetch full game details (without choices if incomplete).

get-game-result(game-id): Fetch completed game result including choices and payout info.

has-player-chosen(game-id, player): Check if a player has submitted their choice.

get-next-game-id(): Returns the next available game ID.

Usage

Deploy the contract to a Stacks address.

Players create and join games using create-game and join-game.

Players submit choices via make-choice.

Completed games can be queried for results using get-game-result.