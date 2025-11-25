;; Prisoner's Dilemma Contract
;; Users play the classic game theory game for real STX stakes

;; Constants
(define-constant ERR_GAME_NOT_FOUND (err u100))
(define-constant ERR_UNAUTHORIZED (err u101))
(define-constant ERR_ALREADY_PLAYED (err u102))
(define-constant ERR_GAME_NOT_READY (err u103))
(define-constant ERR_INVALID_STAKE (err u104))
(define-constant ERR_GAME_ALREADY_EXISTS (err u105))
(define-constant ERR_CANNOT_JOIN_OWN_GAME (err u106))
(define-constant ERR_GAME_COMPLETE (err u107))

(define-constant MIN_STAKE u1000000) ;; 1 STX minimum

;; Game choices
(define-constant CHOICE_COOPERATE u1)
(define-constant CHOICE_DEFECT u2)

;; Data Maps
(define-map games
    uint
    {
        player1: principal,
        player2: (optional principal),
        stake: uint,
        player1-choice: (optional uint),
        player2-choice: (optional uint),
        complete: bool
    }
)

(define-map game-counter principal uint)

;; Data Variables
(define-data-var next-game-id uint u0)

;; Private Functions
(define-private (calculate-payouts (p1-choice uint) (p2-choice uint) (stake uint))
    ;; Returns (p1-payout p2-payout)
    ;; Both cooperate: both get 75% of 2x stake (3/2 stake each)
    ;; Both defect: both get nothing back
    ;; One defects, one cooperates: defector gets 2x stake, cooperator gets nothing
    (if (and (is-eq p1-choice CHOICE_COOPERATE) (is-eq p2-choice CHOICE_COOPERATE))
        {p1: (/ (* stake u3) u2), p2: (/ (* stake u3) u2)} ;; mutual cooperation
        (if (and (is-eq p1-choice CHOICE_DEFECT) (is-eq p2-choice CHOICE_DEFECT))
            {p1: u0, p2: u0} ;; mutual defection
            (if (is-eq p1-choice CHOICE_DEFECT)
                {p1: (* stake u2), p2: u0} ;; p1 defects, p2 cooperates
                {p1: u0, p2: (* stake u2)} ;; p2 defects, p1 cooperates
            )
        )
    )
)

;; Public Functions

;; Create a new game
(define-public (create-game (stake uint))
    (let
        (
            (game-id (var-get next-game-id))
        )
        ;; Validate stake amount
        (asserts! (>= stake MIN_STAKE) ERR_INVALID_STAKE)

        ;; Transfer stake from player
        (try! (stx-transfer? stake tx-sender (as-contract tx-sender)))

        ;; Create game
        (map-set games game-id {
            player1: tx-sender,
            player2: none,
            stake: stake,
            player1-choice: none,
            player2-choice: none,
            complete: false
        })

        ;; Increment game counter
        (var-set next-game-id (+ game-id u1))

        (ok game-id)
    )
)

;; Join an existing game
(define-public (join-game (game-id uint))
    (let
        (
            (game (unwrap! (map-get? games game-id) ERR_GAME_NOT_FOUND))
        )
        ;; Check that game isn't complete
        (asserts! (not (get complete game)) ERR_GAME_COMPLETE)

        ;; Check that player2 slot is available
        (asserts! (is-none (get player2 game)) ERR_ALREADY_PLAYED)

        ;; Check that player isn't joining their own game
        (asserts! (not (is-eq tx-sender (get player1 game))) ERR_CANNOT_JOIN_OWN_GAME)

        ;; Transfer stake from player
        (try! (stx-transfer? (get stake game) tx-sender (as-contract tx-sender)))

        ;; Update game with player2
        (map-set games game-id (merge game {player2: (some tx-sender)}))

        (ok true)
    )
)

;; Make a choice (cooperate or defect)
(define-public (make-choice (game-id uint) (choice uint))
    (let
        (
            (game (unwrap! (map-get? games game-id) ERR_GAME_NOT_FOUND))
            (stake (get stake game))
        )
        ;; Validate choice
        (asserts! (or (is-eq choice CHOICE_COOPERATE) (is-eq choice CHOICE_DEFECT)) ERR_UNAUTHORIZED)

        ;; Check that game isn't complete
        (asserts! (not (get complete game)) ERR_GAME_COMPLETE)

        ;; Check that both players have joined
        (asserts! (is-some (get player2 game)) ERR_GAME_NOT_READY)

        ;; Determine if player is player1 or player2 and record choice
        (if (is-eq tx-sender (get player1 game))
            (begin
                ;; Player 1 making choice
                (asserts! (is-none (get player1-choice game)) ERR_ALREADY_PLAYED)
                (let
                    (
                        (updated-game (merge game {player1-choice: (some choice)}))
                    )
                    (map-set games game-id updated-game)

                    ;; Check if both choices are now made
                    (if (is-some (get player2-choice updated-game))
                        (resolve-game game-id)
                        (ok true)
                    )
                )
            )
            (if (is-eq tx-sender (unwrap! (get player2 game) ERR_UNAUTHORIZED))
                (begin
                    ;; Player 2 making choice
                    (asserts! (is-none (get player2-choice game)) ERR_ALREADY_PLAYED)
                    (let
                        (
                            (updated-game (merge game {player2-choice: (some choice)}))
                        )
                        (map-set games game-id updated-game)

                        ;; Check if both choices are now made
                        (if (is-some (get player1-choice updated-game))
                            (resolve-game game-id)
                            (ok true)
                        )
                    )
                )
                ERR_UNAUTHORIZED
            )
        )
    )
)

;; Resolve the game and distribute payouts
(define-private (resolve-game (game-id uint))
    (let
        (
            (game (unwrap! (map-get? games game-id) ERR_GAME_NOT_FOUND))
            (p1-choice (unwrap! (get player1-choice game) ERR_GAME_NOT_READY))
            (p2-choice (unwrap! (get player2-choice game) ERR_GAME_NOT_READY))
            (stake (get stake game))
            (payouts (calculate-payouts p1-choice p2-choice stake))
            (p1-payout (get p1 payouts))
            (p2-payout (get p2 payouts))
        )
        ;; Mark game as complete
        (map-set games game-id (merge game {complete: true}))

        ;; Distribute payouts
        (if (> p1-payout u0)
            (try! (as-contract (stx-transfer? p1-payout tx-sender (get player1 game))))
            true
        )

        (if (> p2-payout u0)
            (try! (as-contract (stx-transfer? p2-payout tx-sender (unwrap-panic (get player2 game)))))
            true
        )

        (ok true)
    )
)

;; Read-only Functions

;; Get game details
(define-read-only (get-game (game-id uint))
    (ok (map-get? games game-id))
)

;; Get game result (only shows choices if game is complete)
(define-read-only (get-game-result (game-id uint))
    (let
        (
            (game (unwrap! (map-get? games game-id) ERR_GAME_NOT_FOUND))
        )
        (if (get complete game)
            (ok {
                player1: (get player1 game),
                player2: (get player2 game),
                player1-choice: (get player1-choice game),
                player2-choice: (get player2-choice game),
                stake: (get stake game)
            })
            ERR_GAME_NOT_READY
        )
    )
)

;; Check if a player has made their choice (without revealing it)
(define-read-only (has-player-chosen (game-id uint) (player principal))
    (let
        (
            (game (unwrap! (map-get? games game-id) ERR_GAME_NOT_FOUND))
        )
        (ok
            (if (is-eq player (get player1 game))
                (is-some (get player1-choice game))
                (if (is-eq (some player) (get player2 game))
                    (is-some (get player2-choice game))
                    false
                )
            )
        )
    )
)

;; Get next game ID
(define-read-only (get-next-game-id)
    (ok (var-get next-game-id))
)
