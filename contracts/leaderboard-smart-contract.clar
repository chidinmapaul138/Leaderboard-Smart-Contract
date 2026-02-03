(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_SCORE (err u101))
(define-constant ERR_PLAYER_NOT_FOUND (err u102))
(define-constant ERR_INVALID_LIMIT (err u103))
(define-constant ERR_INVALID_OFFSET (err u104))
(define-constant ERR_GAME_NOT_FOUND (err u105))
(define-constant ERR_ACHIEVEMENT_NOT_FOUND (err u106))
(define-constant ERR_SEASON_NOT_FOUND (err u107))
(define-constant ERR_INVALID_DURATION (err u108))

(define-constant ACHIEVEMENT_FIRST_SCORE u1)
(define-constant ACHIEVEMENT_SCORE_100 u2)
(define-constant ACHIEVEMENT_SCORE_1000 u3)
(define-constant ACHIEVEMENT_VETERAN u4)
(define-constant ACHIEVEMENT_CHAMPION u5)
(define-constant ACHIEVEMENT_PROLIFIC u6)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant MAX_LEADERBOARD_SIZE u50)
(define-constant MAX_PLAYERS u100)
 (define-constant PAGE_SIZE u10)

(define-data-var next-player-id uint u1)
(define-data-var next-game-id uint u1)
(define-data-var next-season-id uint u1)

(define-map players
    { player-id: uint }
    {
        address: principal,
        username: (string-ascii 50),
        total-score: uint,
        games-played: uint,
        created-at: uint
    }
)

(define-map player-addresses
    { address: principal }
    { player-id: uint }
)

(define-map games
    { game-id: uint }
    {
        name: (string-ascii 100),
        creator: principal,
        active: bool,
        created-at: uint
    }
)

(define-map game-scores
    { game-id: uint, player-id: uint }
    {
        score: uint,
        submitted-at: uint,
        rank: uint
    }
)

(define-map leaderboard-entries
    { game-id: uint, rank: uint }
    { player-id: uint }
)

(define-map game-player-count
    { game-id: uint }
    { count: uint }
)

(define-map player-achievements
    { player-id: uint, achievement-id: uint }
    {
        earned-at: uint,
        value: uint
    }
)

(define-map achievement-holders
    { achievement-id: uint }
    { count: uint }
)

(define-map seasons
    { game-id: uint, season-id: uint }
    {
        start-block: uint,
        end-block: uint,
        duration-blocks: uint,
        active: bool,
        winner-id: (optional uint),
        winner-score: uint
    }
)

(define-map game-current-season
    { game-id: uint }
    { season-id: uint }
)

(define-map season-scores
    { game-id: uint, season-id: uint, player-id: uint }
    {
        score: uint,
        submitted-at: uint,
        rank: uint
    }
)

(define-map season-leaderboard
    { game-id: uint, season-id: uint, rank: uint }
    { player-id: uint }
)

(define-private (get-block-height)
    stacks-block-height
)

(define-public (register-player (username (string-ascii 50)))
    (let
        (
            (caller tx-sender)
            (player-id (var-get next-player-id))
        )
        (asserts! (is-none (map-get? player-addresses { address: caller })) ERR_UNAUTHORIZED)
        
        (map-set players
            { player-id: player-id }
            {
                address: caller,
                username: username,
                total-score: u0,
                games-played: u0,
                created-at: (get-block-height)
            }
        )
        
        (map-set player-addresses
            { address: caller }
            { player-id: player-id }
        )
        
        (var-set next-player-id (+ player-id u1))
        (ok player-id)
    )
)

(define-public (create-game (name (string-ascii 100)))
    (let
        (
            (game-id (var-get next-game-id))
        )
        (map-set games
            { game-id: game-id }
            {
                name: name,
                creator: tx-sender,
                active: true,
                created-at: (get-block-height)
            }
        )
        
        (map-set game-player-count
            { game-id: game-id }
            { count: u0 }
        )
        
        (var-set next-game-id (+ game-id u1))
        (ok game-id)
    )
)

(define-public (submit-score (game-id uint) (score uint))
    (let
        (
            (caller tx-sender)
            (player-lookup (map-get? player-addresses { address: caller }))
            (game-info (map-get? games { game-id: game-id }))
        )
        (asserts! (is-some player-lookup) ERR_UNAUTHORIZED)
        (asserts! (is-some game-info) ERR_GAME_NOT_FOUND)
        (asserts! (> score u0) ERR_INVALID_SCORE)
        (asserts! (get active (unwrap! game-info ERR_GAME_NOT_FOUND)) ERR_GAME_NOT_FOUND)
        
        (let
            (
                (player-id (get player-id (unwrap! player-lookup ERR_UNAUTHORIZED)))
                (current-player (unwrap! (map-get? players { player-id: player-id }) ERR_PLAYER_NOT_FOUND))
                (existing-score (map-get? game-scores { game-id: game-id, player-id: player-id }))
                (is-new-player (is-none existing-score))
            )
            (if (is-some existing-score)
                (let
                    (
                        (old-score (get score (unwrap! existing-score ERR_PLAYER_NOT_FOUND)))
                    )
                    (if (> score old-score)
                        (begin
                            (map-set game-scores
                                { game-id: game-id, player-id: player-id }
                                {
                                    score: score,
                                    submitted-at: (get-block-height),
                                    rank: u0
                                }
                            )
                            (map-set players
                                { player-id: player-id }
                                (merge current-player
                                    {
                                        total-score: (+ (get total-score current-player) (- score old-score))
                                    }
                                )
                            )
                            (ok true)
                        )
                        (ok false)
                    )
                )
                (begin
                    (map-set game-scores
                        { game-id: game-id, player-id: player-id }
                        {
                            score: score,
                            submitted-at: (get-block-height),
                            rank: u0
                        }
                    )
                    (map-set players
                        { player-id: player-id }
                        (merge current-player
                            {
                                total-score: (+ (get total-score current-player) score),
                                games-played: (+ (get games-played current-player) u1)
                            }
                        )
                    )
                    (if is-new-player
                        (let
                            (
                                (current-count (default-to { count: u0 } (map-get? game-player-count { game-id: game-id })))
                            )
                            (map-set game-player-count
                                { game-id: game-id }
                                { count: (+ (get count current-count) u1) }
                            )
                        )
                        true
                    )
                    (unwrap-panic (check-and-award-achievements player-id score))
                    (ok true)
                )
            )
        )
    )
)

(define-private (check-and-award-achievements (player-id uint) (score uint))
    (let
        (
            (player-info (unwrap! (map-get? players { player-id: player-id }) (ok false)))
            (total-score (get total-score player-info))
            (games-played (get games-played player-info))
        )
        (begin
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_FIRST_SCORE u1 (> games-played u0)))
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_SCORE_100 u100 (>= score u100)))
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_SCORE_1000 u1000 (>= score u1000)))
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_VETERAN u10 (>= games-played u10)))
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_CHAMPION u5000 (>= total-score u5000)))
            (unwrap-panic (award-achievement-if-eligible player-id ACHIEVEMENT_PROLIFIC u25 (>= games-played u25)))
            (ok true)
        )
    )
)

(define-private (award-achievement-if-eligible (player-id uint) (achievement-id uint) (threshold uint) (condition bool))
    (if (and condition (is-none (map-get? player-achievements { player-id: player-id, achievement-id: achievement-id })))
        (begin
            (map-set player-achievements
                { player-id: player-id, achievement-id: achievement-id }
                {
                    earned-at: (get-block-height),
                    value: threshold
                }
            )
            (let
                (
                    (current-holders (default-to { count: u0 } (map-get? achievement-holders { achievement-id: achievement-id })))
                )
                (map-set achievement-holders
                    { achievement-id: achievement-id }
                    { count: (+ (get count current-holders) u1) }
                )
            )
            (ok true)
        )
        (ok false)
    )
)

(define-public (toggle-game-status (game-id uint))
    (let
        (
            (game-info (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator game-info)) ERR_UNAUTHORIZED)
        
        (map-set games
            { game-id: game-id }
            (merge game-info { active: (not (get active game-info)) })
        )
        (ok true)
    )
)

(define-public (set-player-rank (game-id uint) (player-id uint) (rank uint))
    (let
        (
            (game-info (map-get? games { game-id: game-id }))
            (score-info (map-get? game-scores { game-id: game-id, player-id: player-id }))
        )
        (asserts! (is-some game-info) ERR_GAME_NOT_FOUND)
        (asserts! (is-some score-info) ERR_PLAYER_NOT_FOUND)
        (asserts! (is-eq tx-sender (get creator (unwrap! game-info ERR_GAME_NOT_FOUND))) ERR_UNAUTHORIZED)
        
        (map-set game-scores
            { game-id: game-id, player-id: player-id }
            (merge (unwrap! score-info ERR_PLAYER_NOT_FOUND) { rank: rank })
        )
        
        (map-set leaderboard-entries
            { game-id: game-id, rank: rank }
            { player-id: player-id }
        )
        
        (ok true)
    )
)

(define-read-only (get-player-info (player-id uint))
    (map-get? players { player-id: player-id })
)

(define-read-only (get-player-by-address (address principal))
    (match (map-get? player-addresses { address: address })
        player-entry (map-get? players { player-id: (get player-id player-entry) })
        none
    )
)

(define-read-only (get-game-info (game-id uint))
    (map-get? games { game-id: game-id })
)

(define-read-only (get-player-score (game-id uint) (player-id uint))
    (map-get? game-scores { game-id: game-id, player-id: player-id })
)

(define-read-only (get-player-rank (game-id uint) (player-id uint))
    (match (map-get? game-scores { game-id: game-id, player-id: player-id })
        score-info (ok (get rank score-info))
        ERR_PLAYER_NOT_FOUND
    )
)

(define-read-only (get-total-players)
    (- (var-get next-player-id) u1)
)

(define-read-only (get-total-games)
    (- (var-get next-game-id) u1)
)

(define-read-only (get-game-player-count (game-id uint))
    (match (map-get? game-player-count { game-id: game-id })
        count-info (ok (get count count-info))
        ERR_GAME_NOT_FOUND
    )
)

(define-read-only (get-leaderboard-entry (game-id uint) (rank uint))
    (match (map-get? leaderboard-entries { game-id: game-id, rank: rank })
        entry (let
            (
                (player-id (get player-id entry))
                (player-info (map-get? players { player-id: player-id }))
                (score-info (map-get? game-scores { game-id: game-id, player-id: player-id }))
            )
            (match player-info
                p-info (match score-info
                    s-info (some {
                        rank: rank,
                        player-id: player-id,
                        username: (get username p-info),
                        score: (get score s-info),
                        submitted-at: (get submitted-at s-info)
                    })
                    none
                )
                none
            )
        )
        none
    )
)

(define-read-only (get-top-players (game-id uint) (limit uint))
    (begin
        (asserts! (> limit u0) ERR_INVALID_LIMIT)
        (asserts! (<= limit u20) ERR_INVALID_LIMIT)
        (asserts! (is-some (map-get? games { game-id: game-id })) ERR_GAME_NOT_FOUND)
        
        (ok (list 
            (get-leaderboard-entry game-id u1)
            (get-leaderboard-entry game-id u2)
            (get-leaderboard-entry game-id u3)
            (get-leaderboard-entry game-id u4)
            (get-leaderboard-entry game-id u5)
            (get-leaderboard-entry game-id u6)
            (get-leaderboard-entry game-id u7)
            (get-leaderboard-entry game-id u8)
            (get-leaderboard-entry game-id u9)
            (get-leaderboard-entry game-id u10)
            (get-leaderboard-entry game-id u11)
            (get-leaderboard-entry game-id u12)
            (get-leaderboard-entry game-id u13)
            (get-leaderboard-entry game-id u14)
            (get-leaderboard-entry game-id u15)
            (get-leaderboard-entry game-id u16)
            (get-leaderboard-entry game-id u17)
            (get-leaderboard-entry game-id u18)
            (get-leaderboard-entry game-id u19)
            (get-leaderboard-entry game-id u20)
        ))
    )
)

(define-read-only (get-leaderboard-page (game-id uint) (offset uint))
    (let
        (
            (game-info (map-get? games { game-id: game-id }))
            (max-offset (- MAX_LEADERBOARD_SIZE PAGE_SIZE))
        )
        (begin
            (asserts! (is-some game-info) ERR_GAME_NOT_FOUND)
            (asserts! (<= offset max-offset) ERR_INVALID_OFFSET)
            (ok (list
                (get-leaderboard-entry game-id (+ offset u1))
                (get-leaderboard-entry game-id (+ offset u2))
                (get-leaderboard-entry game-id (+ offset u3))
                (get-leaderboard-entry game-id (+ offset u4))
                (get-leaderboard-entry game-id (+ offset u5))
                (get-leaderboard-entry game-id (+ offset u6))
                (get-leaderboard-entry game-id (+ offset u7))
                (get-leaderboard-entry game-id (+ offset u8))
                (get-leaderboard-entry game-id (+ offset u9))
                (get-leaderboard-entry game-id (+ offset u10))
            ))
        )
    )
)

(define-read-only (get-player-position (game-id uint) (player-id uint))
    (match (map-get? game-scores { game-id: game-id, player-id: player-id })
        score-info (let
            (
                (player-score (get score score-info))
                (better-players (fold count-better-player (list 
                    u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
                    u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                    u41 u42 u43 u44 u45 u46 u47 u48 u49 u50
                ) { game-id: game-id, target-score: player-score, count: u0 }))
            )
            (ok (+ (get count better-players) u1))
        )
        ERR_PLAYER_NOT_FOUND
    )
)

(define-private (count-better-player (check-player-id uint) (context { game-id: uint, target-score: uint, count: uint }))
    (let
        (
            (game-id (get game-id context))
            (target-score (get target-score context))
            (current-count (get count context))
            (player-score-info (map-get? game-scores { game-id: game-id, player-id: check-player-id }))
        )
        (match player-score-info
            score-info (if (> (get score score-info) target-score)
                { game-id: game-id, target-score: target-score, count: (+ current-count u1) }
                context
            )
            context
        )
    )
)

(define-read-only (get-game-statistics (game-id uint))
    (let
        (
            (game-info (map-get? games { game-id: game-id }))
            (player-count (default-to { count: u0 } (map-get? game-player-count { game-id: game-id })))
        )
        (match game-info
            info (ok {
                name: (get name info),
                creator: (get creator info),
                active: (get active info),
                created-at: (get created-at info),
                total-players: (get count player-count)
            })
            ERR_GAME_NOT_FOUND
        )
    )
)

(define-read-only (check-player-exists (address principal))
    (is-some (map-get? player-addresses { address: address }))
)

(define-read-only (check-game-exists (game-id uint))
    (is-some (map-get? games { game-id: game-id }))
)

(define-read-only (is-game-active (game-id uint))
    (match (map-get? games { game-id: game-id })
        game-info (ok (get active game-info))
        ERR_GAME_NOT_FOUND
    )
)

(define-read-only (get-player-total-score (player-id uint))
    (match (map-get? players { player-id: player-id })
        player-info (ok (get total-score player-info))
        ERR_PLAYER_NOT_FOUND
    )
)

(define-read-only (get-player-games-count (player-id uint))
    (match (map-get? players { player-id: player-id })
        player-info (ok (get games-played player-info))
        ERR_PLAYER_NOT_FOUND
    )
)

(define-read-only (get-high-score (game-id uint))
    (let
        (
            (all-scores (fold collect-score (list 
                u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
                u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                u41 u42 u43 u44 u45 u46 u47 u48 u49 u50
            ) { game-id: game-id, max-score: u0 }))
        )
        (ok (get max-score all-scores))
    )
)

(define-private (collect-score (player-id uint) (context { game-id: uint, max-score: uint }))
    (let
        (
            (game-id (get game-id context))
            (current-max (get max-score context))
            (player-score-info (map-get? game-scores { game-id: game-id, player-id: player-id }))
        )
        (match player-score-info
            score-info (let
                (
                    (player-score (get score score-info))
                )
                { game-id: game-id, max-score: (if (> player-score current-max) player-score current-max) }
            )
            context
        )
    )
)

(define-read-only (get-player-average-score (player-id uint))
    (match (map-get? players { player-id: player-id })
        player-info (let
            (
                (total-score (get total-score player-info))
                (games-played (get games-played player-info))
            )
            (if (> games-played u0)
                (ok (/ total-score games-played))
                (ok u0)
            )
        )
        ERR_PLAYER_NOT_FOUND
    )
)

(define-read-only (get-player-achievement (player-id uint) (achievement-id uint))
    (map-get? player-achievements { player-id: player-id, achievement-id: achievement-id })
)

(define-read-only (get-player-achievements (player-id uint))
    (begin
        (asserts! (is-some (map-get? players { player-id: player-id })) ERR_PLAYER_NOT_FOUND)
        (ok (list
            (get-player-achievement player-id ACHIEVEMENT_FIRST_SCORE)
            (get-player-achievement player-id ACHIEVEMENT_SCORE_100)
            (get-player-achievement player-id ACHIEVEMENT_SCORE_1000)
            (get-player-achievement player-id ACHIEVEMENT_VETERAN)
            (get-player-achievement player-id ACHIEVEMENT_CHAMPION)
            (get-player-achievement player-id ACHIEVEMENT_PROLIFIC)
        ))
    )
)

(define-read-only (get-achievement-holders-count (achievement-id uint))
    (match (map-get? achievement-holders { achievement-id: achievement-id })
        holders-info (ok (get count holders-info))
        (ok u0)
    )
)

(define-read-only (get-achievement-rarity (achievement-id uint))
    (let
        (
            (holders-count (unwrap! (get-achievement-holders-count achievement-id) (ok u0)))
            (total-players (get-total-players))
        )
        (if (> total-players u0)
            (ok (/ (* holders-count u100) total-players))
            (ok u0)
        )
    )
)

(define-read-only (has-player-achievement (player-id uint) (achievement-id uint))
    (is-some (map-get? player-achievements { player-id: player-id, achievement-id: achievement-id }))
)

(define-read-only (get-player-achievement-count (player-id uint))
    (begin
        (asserts! (is-some (map-get? players { player-id: player-id })) ERR_PLAYER_NOT_FOUND)
        (let
            (
                (achievements (list ACHIEVEMENT_FIRST_SCORE ACHIEVEMENT_SCORE_100 ACHIEVEMENT_SCORE_1000 ACHIEVEMENT_VETERAN ACHIEVEMENT_CHAMPION ACHIEVEMENT_PROLIFIC))
                (achievement-count (fold count-player-achievement achievements { player-id: player-id, count: u0 }))
            )
            (ok (get count achievement-count))
        )
    )
)

(define-private (count-player-achievement (achievement-id uint) (context { player-id: uint, count: uint }))
    (let
        (
            (player-id (get player-id context))
            (current-count (get count context))
        )
        (if (has-player-achievement player-id achievement-id)
            { player-id: player-id, count: (+ current-count u1) }
            context
        )
    )
)

(define-read-only (get-total-achievement-types)
    (ok u6)
)

(define-public (create-season (game-id uint) (duration-blocks uint))
    (let
        (
            (game-info (map-get? games { game-id: game-id }))
            (season-id (var-get next-season-id))
            (current-block (get-block-height))
        )
        (asserts! (is-some game-info) ERR_GAME_NOT_FOUND)
        (asserts! (is-eq tx-sender (get creator (unwrap! game-info ERR_GAME_NOT_FOUND))) ERR_UNAUTHORIZED)
        (asserts! (> duration-blocks u0) ERR_INVALID_DURATION)
        
        (map-set seasons
            { game-id: game-id, season-id: season-id }
            {
                start-block: current-block,
                end-block: (+ current-block duration-blocks),
                duration-blocks: duration-blocks,
                active: true,
                winner-id: none,
                winner-score: u0
            }
        )
        
        (map-set game-current-season
            { game-id: game-id }
            { season-id: season-id }
        )
        
        (var-set next-season-id (+ season-id u1))
        (ok season-id)
    )
)

(define-public (submit-season-score (game-id uint) (score uint))
    (let
        (
            (caller tx-sender)
            (player-lookup (map-get? player-addresses { address: caller }))
            (current-season-info (map-get? game-current-season { game-id: game-id }))
        )
        (asserts! (is-some player-lookup) ERR_UNAUTHORIZED)
        (asserts! (is-some current-season-info) ERR_SEASON_NOT_FOUND)
        (asserts! (> score u0) ERR_INVALID_SCORE)
        
        (let
            (
                (player-id (get player-id (unwrap! player-lookup ERR_UNAUTHORIZED)))
                (season-id (get season-id (unwrap! current-season-info ERR_SEASON_NOT_FOUND)))
                (season-info (unwrap! (map-get? seasons { game-id: game-id, season-id: season-id }) ERR_SEASON_NOT_FOUND))
                (current-block (get-block-height))
            )
            (asserts! (get active season-info) ERR_SEASON_NOT_FOUND)
            (asserts! (<= current-block (get end-block season-info)) ERR_SEASON_NOT_FOUND)
            
            (let
                (
                    (existing-score (map-get? season-scores { game-id: game-id, season-id: season-id, player-id: player-id }))
                )
                (if (is-some existing-score)
                    (let
                        (
                            (old-score (get score (unwrap! existing-score ERR_PLAYER_NOT_FOUND)))
                        )
                        (if (> score old-score)
                            (begin
                                (map-set season-scores
                                    { game-id: game-id, season-id: season-id, player-id: player-id }
                                    {
                                        score: score,
                                        submitted-at: current-block,
                                        rank: u0
                                    }
                                )
                                (ok true)
                            )
                            (ok false)
                        )
                    )
                    (begin
                        (map-set season-scores
                            { game-id: game-id, season-id: season-id, player-id: player-id }
                            {
                                score: score,
                                submitted-at: current-block,
                                rank: u0
                            }
                        )
                        (ok true)
                    )
                )
            )
        )
    )
)

(define-public (end-season (game-id uint) (season-id uint) (winner-id uint))
    (let
        (
            (game-info (map-get? games { game-id: game-id }))
            (season-info (map-get? seasons { game-id: game-id, season-id: season-id }))
        )
        (asserts! (is-some game-info) ERR_GAME_NOT_FOUND)
        (asserts! (is-some season-info) ERR_SEASON_NOT_FOUND)
        (asserts! (is-eq tx-sender (get creator (unwrap! game-info ERR_GAME_NOT_FOUND))) ERR_UNAUTHORIZED)
        
        (let
            (
                (season-data (unwrap! season-info ERR_SEASON_NOT_FOUND))
                (winner-score-info (map-get? season-scores { game-id: game-id, season-id: season-id, player-id: winner-id }))
            )
            (asserts! (get active season-data) ERR_SEASON_NOT_FOUND)
            (asserts! (is-some winner-score-info) ERR_PLAYER_NOT_FOUND)
            
            (map-set seasons
                { game-id: game-id, season-id: season-id }
                (merge season-data {
                    active: false,
                    winner-id: (some winner-id),
                    winner-score: (get score (unwrap! winner-score-info ERR_PLAYER_NOT_FOUND))
                })
            )
            (ok true)
        )
    )
)

(define-read-only (get-season-info (game-id uint) (season-id uint))
    (map-get? seasons { game-id: game-id, season-id: season-id })
)

(define-read-only (get-current-season (game-id uint))
    (match (map-get? game-current-season { game-id: game-id })
        season-info (let
            (
                (season-id (get season-id season-info))
            )
            (ok (map-get? seasons { game-id: game-id, season-id: season-id }))
        )
        ERR_SEASON_NOT_FOUND
    )
)

(define-read-only (get-season-score (game-id uint) (season-id uint) (player-id uint))
    (map-get? season-scores { game-id: game-id, season-id: season-id, player-id: player-id })
)

(define-read-only (get-season-winner (game-id uint) (season-id uint))
    (match (map-get? seasons { game-id: game-id, season-id: season-id })
        season-info (ok {
            winner-id: (get winner-id season-info),
            winner-score: (get winner-score season-info),
            active: (get active season-info)
        })
        ERR_SEASON_NOT_FOUND
    )
)

(define-read-only (is-season-active (game-id uint) (season-id uint))
    (match (map-get? seasons { game-id: game-id, season-id: season-id })
        season-info (let
            (
                (current-block (get-block-height))
                (end-block (get end-block season-info))
            )
            (ok (and (get active season-info) (<= current-block end-block)))
        )
        ERR_SEASON_NOT_FOUND
    )
)

(define-read-only (get-season-time-remaining (game-id uint) (season-id uint))
    (match (map-get? seasons { game-id: game-id, season-id: season-id })
        season-info (let
            (
                (current-block (get-block-height))
                (end-block (get end-block season-info))
            )
            (if (> end-block current-block)
                (ok (- end-block current-block))
                (ok u0)
            )
        )
        ERR_SEASON_NOT_FOUND
    )
)

(define-read-only (get-player-season-rank (game-id uint) (season-id uint) (player-id uint))
    (match (map-get? season-scores { game-id: game-id, season-id: season-id, player-id: player-id })
        score-info (ok (get rank score-info))
        ERR_PLAYER_NOT_FOUND
    )
)

(define-read-only (get-total-seasons)
    (- (var-get next-season-id) u1)
)

(define-read-only (get-global-player-position (player-id uint))
    (match (map-get? players { player-id: player-id })
        player-info (let
            (
                (target-score (get total-score player-info))
                (result (fold count-better-global (list 
                    u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
                    u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                    u41 u42 u43 u44 u45 u46 u47 u48 u49 u50
                ) { target-score: target-score, count: u0 }))
            )
            (ok (+ (get count result) u1))
        )
        ERR_PLAYER_NOT_FOUND
    )
)

(define-private (count-better-global (check-player-id uint) (context { target-score: uint, count: uint }))
    (let
        (
            (target-score (get target-score context))
            (current-count (get count context))
            (check-info (map-get? players { player-id: check-player-id }))
        )
        (match check-info
            player-info (if (> (get total-score player-info) target-score)
                { target-score: target-score, count: (+ current-count u1) }
                context
            )
            context
        )
    )
)

;; Tipping System Constants
(define-constant ERR_INVALID_TIP_AMOUNT (err u200))
(define-constant ERR_CANNOT_TIP_SELF (err u201))

;; Tipping Data Maps
(define-map player-tips
    { player-id: uint }
    { total-received: uint, total-sent: uint }
)

(define-map game-tips
    { game-id: uint }
    { total-received: uint }
)

;; Tipping Public Functions
(define-public (tip-player (recipient-id uint) (amount uint))
    (let
        (
            (sender tx-sender)
            (recipient-info (unwrap! (map-get? players { player-id: recipient-id }) ERR_PLAYER_NOT_FOUND))
            (recipient-addr (get address recipient-info))
            (sender-info (map-get? player-addresses { address: sender }))
        )
        (asserts! (> amount u0) ERR_INVALID_TIP_AMOUNT)
        (asserts! (not (is-eq sender recipient-addr)) ERR_CANNOT_TIP_SELF)
        
        (try! (stx-transfer? amount sender recipient-addr))
        
        (map-set player-tips
            { player-id: recipient-id }
            { 
                total-received: (+ (get total-received (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: recipient-id }))) amount),
                total-sent: (get total-sent (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: recipient-id })))
            }
        )
        
        (match sender-info
            s-info (let ((sender-id (get player-id s-info)))
                (map-set player-tips
                    { player-id: sender-id }
                    {
                        total-received: (get total-received (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: sender-id }))),
                        total-sent: (+ (get total-sent (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: sender-id }))) amount)
                    }
                )
            )
            true
        )
        
        (ok true)
    )
)

(define-public (tip-game-creator (game-id uint) (amount uint))
    (let
        (
            (sender tx-sender)
            (game-info (unwrap! (map-get? games { game-id: game-id }) ERR_GAME_NOT_FOUND))
            (creator-addr (get creator game-info))
            (sender-info (map-get? player-addresses { address: sender }))
        )
        (asserts! (> amount u0) ERR_INVALID_TIP_AMOUNT)
        (asserts! (not (is-eq sender creator-addr)) ERR_CANNOT_TIP_SELF)
        
        (try! (stx-transfer? amount sender creator-addr))
        
        (map-set game-tips
            { game-id: game-id }
            { total-received: (+ (get total-received (default-to { total-received: u0 } (map-get? game-tips { game-id: game-id }))) amount) }
        )
        
        (match sender-info
            s-info (let ((sender-id (get player-id s-info)))
                (map-set player-tips
                    { player-id: sender-id }
                    {
                        total-received: (get total-received (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: sender-id }))),
                        total-sent: (+ (get total-sent (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: sender-id }))) amount)
                    }
                )
            )
            true
        )
        
        (ok true)
    )
)

(define-read-only (get-player-tip-stats (player-id uint))
    (default-to { total-received: u0, total-sent: u0 } (map-get? player-tips { player-id: player-id }))
)

(define-read-only (get-game-tip-stats (game-id uint))
    (default-to { total-received: u0 } (map-get? game-tips { game-id: game-id }))
)

