;; BarterX - Reputation and Rating System Contract
;; Manages user reputation, ratings, and dispute resolution for the barter platform

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-RATING (err u201))
(define-constant ERR-ALREADY-RATED (err u202))
(define-constant ERR-CANNOT-RATE-SELF (err u203))
(define-constant ERR-DISPUTE-NOT-FOUND (err u204))
(define-constant ERR-DISPUTE-RESOLVED (err u205))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u206))
(define-constant ERR-RATING-NOT-FOUND (err u207))
(define-constant ERR-INVALID-DISPUTE-STATUS (err u208))

;; Rating scale constants
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)
(define-constant DEFAULT-REPUTATION u100) ;; Starting reputation score
(define-constant MIN-REPUTATION-FOR-DISPUTES u50)
(define-constant DISPUTE-RESOLUTION-REWARD u10)

;; Dispute status constants
(define-constant DISPUTE-STATUS-OPEN u1)
(define-constant DISPUTE-STATUS-VOTING u2)
(define-constant DISPUTE-STATUS-RESOLVED u3)
(define-constant DISPUTE-STATUS-CLOSED u4)

;; Data Variables
(define-data-var next-rating-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var dispute-voting-period uint u1440) ;; blocks (~10 days)
(define-data-var min-votes-for-resolution uint u3)

;; Data Maps
(define-map user-reputation
    { user: principal }
    {
        total-score: uint,
        total-ratings: uint,
        average-rating: uint,
        successful-trades: uint,
        disputed-trades: uint,
        reputation-level: uint,
        last-updated: uint
    }
)

(define-map user-ratings
    { rating-id: uint }
    {
        rater: principal,
        rated-user: principal,
        score: uint,
        comment: (string-ascii 500),
        trade-id: (optional uint),
        created-at: uint,
        is-verified: bool
    }
)

(define-map rating-pairs
    { rater: principal, rated-user: principal }
    { has-rated: bool, rating-id: uint }
)

(define-map disputes
    { dispute-id: uint }
    {
        reporter: principal,
        reported-user: principal,
        reason: (string-ascii 1000),
        evidence: (string-ascii 1000),
        trade-id: (optional uint),
        status: uint,
        created-at: uint,
        voting-ends-at: uint,
        votes-for: uint,
        votes-against: uint,
        total-voters: uint,
        resolution: (optional (string-ascii 500)),
        resolved-by: (optional principal)
    }
)

(define-map dispute-votes
    { dispute-id: uint, voter: principal }
    { vote: bool, vote-weight: uint, voted-at: uint }
)

(define-map user-badges
    { user: principal, badge-type: (string-ascii 50) }
    { earned-at: uint, description: (string-ascii 200) }
)

(define-map reputation-milestones
    { milestone-id: uint }
    { threshold: uint, badge-name: (string-ascii 50), description: (string-ascii 200) }
)

;; Initialize reputation milestones
(map-set reputation-milestones { milestone-id: u1 } 
    { threshold: u150, badge-name: "Trusted Trader", description: "Completed 5+ successful trades" })
(map-set reputation-milestones { milestone-id: u2 } 
    { threshold: u200, badge-name: "Expert Barterer", description: "Maintained 4.5+ average rating" })
(map-set reputation-milestones { milestone-id: u3 } 
    { threshold: u300, badge-name: "Community Leader", description: "Helped resolve 10+ disputes" })

;; Private Functions
(define-private (get-user-reputation-data (user principal))
    (default-to
        {
            total-score: DEFAULT-REPUTATION,
            total-ratings: u0,
            average-rating: u0,
            successful-trades: u0,
            disputed-trades: u0,
            reputation-level: u1,
            last-updated: u0
        }
        (map-get? user-reputation { user: user })
    )
)

(define-private (calculate-reputation-level (total-score uint) (average-rating uint) (successful-trades uint))
    (if (and (>= total-score u300) (>= average-rating u450) (>= successful-trades u20))
        u5  ;; Master level
        (if (and (>= total-score u250) (>= average-rating u400) (>= successful-trades u15))
            u4  ;; Expert level
            (if (and (>= total-score u200) (>= average-rating u350) (>= successful-trades u10))
                u3  ;; Advanced level
                (if (and (>= total-score u150) (>= average-rating u300) (>= successful-trades u5))
                    u2  ;; Intermediate level
                    u1  ;; Beginner level
                )
            )
        )
    )
)

(define-private (update-user-reputation (user principal) (new-rating uint) (is-successful-trade bool))
    (let
        (
            (current-data (get-user-reputation-data user))
            (new-total-ratings (+ (get total-ratings current-data) u1))
            (new-total-score (+ (get total-score current-data) new-rating))
            (new-average-rating (* (/ new-total-score new-total-ratings) u100))
            (new-successful-trades (if is-successful-trade 
                (+ (get successful-trades current-data) u1) 
                (get successful-trades current-data)))
            (new-reputation-level (calculate-reputation-level new-total-score new-average-rating new-successful-trades))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
        )
        (map-set user-reputation
            { user: user }
            {
                total-score: new-total-score,
                total-ratings: new-total-ratings,
                average-rating: new-average-rating,
                successful-trades: new-successful-trades,
                disputed-trades: (get disputed-trades current-data),
                reputation-level: new-reputation-level,
                last-updated: current-time
            }
        )
        (ok true)
    )
)

(define-private (has-user-rated (rater principal) (rated-user principal))
    (default-to false (get has-rated (map-get? rating-pairs { rater: rater, rated-user: rated-user })))
)

;; Public Functions

;; Rate a user after a trade interaction
(define-public (rate-user (rated-user principal) (score uint) (comment (string-ascii 500)) (trade-id (optional uint)))
    (let
        (
            (rating-id (var-get next-rating-id))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
        )
        (asserts! (not (is-eq tx-sender rated-user)) ERR-CANNOT-RATE-SELF)
        (asserts! (and (>= score MIN-RATING) (<= score MAX-RATING)) ERR-INVALID-RATING)
        (asserts! (not (has-user-rated tx-sender rated-user)) ERR-ALREADY-RATED)
        (asserts! (> (len comment) u0) (err u209))
        
        ;; Create rating record
        (map-set user-ratings
            { rating-id: rating-id }
            {
                rater: tx-sender,
                rated-user: rated-user,
                score: score,
                comment: comment,
                trade-id: trade-id,
                created-at: current-time,
                is-verified: (is-some trade-id)
            }
        )
        
        ;; Mark that this user has rated the other
        (map-set rating-pairs
            { rater: tx-sender, rated-user: rated-user }
            { has-rated: true, rating-id: rating-id }
        )
        
        ;; Update user reputation
        (unwrap! (update-user-reputation rated-user score (>= score u4)) (err u215))
        
        ;; Check for badge achievements
        (unwrap! (check-and-award-badges rated-user) (err u214))
        
        (var-set next-rating-id (+ rating-id u1))
        (ok rating-id)
    )
)

;; Report a dispute against another user
(define-public (report-dispute (reported-user principal) (reason (string-ascii 1000)) (evidence (string-ascii 1000)) (trade-id (optional uint)))
    (let
        (
            (dispute-id (var-get next-dispute-id))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
            (voting-ends-at (+ current-time (var-get dispute-voting-period)))
        )
        (asserts! (not (is-eq tx-sender reported-user)) ERR-CANNOT-RATE-SELF)
        (asserts! (> (len reason) u10) (err u210))
        (asserts! (> (len evidence) u10) (err u211))
        
        ;; Create dispute record
        (map-set disputes
            { dispute-id: dispute-id }
            {
                reporter: tx-sender,
                reported-user: reported-user,
                reason: reason,
                evidence: evidence,
                trade-id: trade-id,
                status: DISPUTE-STATUS-OPEN,
                created-at: current-time,
                voting-ends-at: voting-ends-at,
                votes-for: u0,
                votes-against: u0,
                total-voters: u0,
                resolution: none,
                resolved-by: none
            }
        )
        
        (var-set next-dispute-id (+ dispute-id u1))
        (ok dispute-id)
    )
)

;; Vote on a dispute (community governance)
(define-public (vote-on-dispute (dispute-id uint) (vote-for bool))
    (let
        (
            (voter-reputation (get-user-reputation-score tx-sender))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
        )
        (asserts! (>= voter-reputation MIN-REPUTATION-FOR-DISPUTES) ERR-INSUFFICIENT-REPUTATION)
        
        (match (map-get? disputes { dispute-id: dispute-id })
            dispute-data
            (begin
                (asserts! (is-eq (get status dispute-data) DISPUTE-STATUS-VOTING) ERR-INVALID-DISPUTE-STATUS)
                (asserts! (< current-time (get voting-ends-at dispute-data)) (err u212))
                
                ;; Check if user has already voted
                (asserts! (is-none (map-get? dispute-votes { dispute-id: dispute-id, voter: tx-sender })) (err u213))
                
                ;; Record vote
                (map-set dispute-votes
                    { dispute-id: dispute-id, voter: tx-sender }
                    { vote: vote-for, vote-weight: (/ voter-reputation u10), voted-at: current-time }
                )
                
                ;; Update dispute vote counts
                (let
                    (
                        (vote-weight (/ voter-reputation u10))
                        (new-votes-for (if vote-for (+ (get votes-for dispute-data) vote-weight) (get votes-for dispute-data)))
                        (new-votes-against (if (not vote-for) (+ (get votes-against dispute-data) vote-weight) (get votes-against dispute-data)))
                        (new-total-voters (+ (get total-voters dispute-data) u1))
                    )
                    (map-set disputes
                        { dispute-id: dispute-id }
                        (merge dispute-data {
                            votes-for: new-votes-for,
                            votes-against: new-votes-against,
                            total-voters: new-total-voters
                        })
                    )
                    
                    ;; Auto-resolve if enough votes
                    (begin
                        (if (>= new-total-voters (var-get min-votes-for-resolution))
                            (unwrap! (auto-resolve-dispute dispute-id) (err u217))
                            true
                        )
                        (ok true)
                    )
                )
            )
            ERR-DISPUTE-NOT-FOUND
        )
    )
)

;; Auto-resolve dispute based on votes
(define-private (auto-resolve-dispute (dispute-id uint))
    (match (map-get? disputes { dispute-id: dispute-id })
        dispute-data
        (let
            (
                (votes-for (get votes-for dispute-data))
                (votes-against (get votes-against dispute-data))
                (resolution-text (if (> votes-for votes-against) 
                    "Community voted in favor of the reporter" 
                    "Community voted in favor of the reported user"))
                (penalize-user (> votes-for votes-against))
            )
            ;; Update dispute status
            (map-set disputes
                { dispute-id: dispute-id }
                (merge dispute-data {
                    status: DISPUTE-STATUS-RESOLVED,
                    resolution: (some resolution-text),
                    resolved-by: (some CONTRACT-OWNER)
                })
            )
            
            ;; Apply reputation penalty if dispute was upheld
            (begin
                (if penalize-user
                    (unwrap! (apply-reputation-penalty (get reported-user dispute-data)) (err u216))
                    true
                )
                (ok true)
            )
        )
        ERR-DISPUTE-NOT-FOUND
    )
)

;; Apply reputation penalty for upheld disputes
(define-private (apply-reputation-penalty (user principal))
    (let ((current-data (get-user-reputation-data user)))
        (map-set user-reputation
            { user: user }
            (merge current-data {
                total-score: (if (> (get total-score current-data) u20) 
                    (- (get total-score current-data) u20) 
                    u1),
                disputed-trades: (+ (get disputed-trades current-data) u1)
            })
        )
        (ok true)
    )
)

;; Check and award badges based on reputation milestones
(define-private (check-and-award-badges (user principal))
    (let ((user-data (get-user-reputation-data user)))
        ;; This is a simplified version - in practice, you'd iterate through all milestones
        (if (and (>= (get total-score user-data) u150) (>= (get successful-trades user-data) u5))
            (award-badge user "Trusted Trader" "Completed 5+ successful trades")
            (ok true)
        )
    )
)

;; Award a badge to a user
(define-private (award-badge (user principal) (badge-type (string-ascii 50)) (description (string-ascii 200)))
    (let ((current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1)))))
        ;; Check if user already has this badge
        (if (is-none (map-get? user-badges { user: user, badge-type: badge-type }))
            (begin
                (map-set user-badges
                    { user: user, badge-type: badge-type }
                    { earned-at: current-time, description: description }
                )
                (ok true)
            )
            (ok false)
        )
    )
)

;; Read-only Functions

;; Get user's reputation score
(define-read-only (get-user-reputation-score (user principal))
    (get total-score (get-user-reputation-data user))
)

;; Get user's full reputation data
(define-read-only (get-user-reputation-data-public (user principal))
    (get-user-reputation-data user)
)

;; Get user's average rating
(define-read-only (get-user-average-rating (user principal))
    (get average-rating (get-user-reputation-data user))
)

;; Get rating information
(define-read-only (get-rating-info (rating-id uint))
    (map-get? user-ratings { rating-id: rating-id })
)

;; Get dispute information
(define-read-only (get-dispute-info (dispute-id uint))
    (map-get? disputes { dispute-id: dispute-id })
)

;; Check if user has a specific badge
(define-read-only (has-badge (user principal) (badge-type (string-ascii 50)))
    (is-some (map-get? user-badges { user: user, badge-type: badge-type }))
)

;; Get user's badge information
(define-read-only (get-user-badge (user principal) (badge-type (string-ascii 50)))
    (map-get? user-badges { user: user, badge-type: badge-type })
)

;; Get next rating ID
(define-read-only (get-next-rating-id)
    (var-get next-rating-id)
)

;; Get next dispute ID
(define-read-only (get-next-dispute-id)
    (var-get next-dispute-id)
)

;; Check if user can vote on disputes
(define-read-only (can-vote-on-disputes (user principal))
    (>= (get-user-reputation-score user) MIN-REPUTATION-FOR-DISPUTES)
)

;; Get user's reputation level
(define-read-only (get-user-reputation-level (user principal))
    (get reputation-level (get-user-reputation-data user))
)

;; Check if two users have rated each other
(define-read-only (have-users-rated (user-a principal) (user-b principal))
    {
        a-rated-b: (has-user-rated user-a user-b),
        b-rated-a: (has-user-rated user-b user-a)
    }
)
