;; BarterX - Main Barter System Contract
;; A decentralized platform for tokenized bartering of goods and services

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ASSET-NOT-FOUND (err u101))
(define-constant ERR-OFFER-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u104))
(define-constant ERR-OFFER-EXPIRED (err u105))
(define-constant ERR-INVALID-TRADE-PARTIES (err u106))

;; Data Variables
(define-data-var next-asset-id uint u1)
(define-data-var next-offer-id uint u1)
(define-data-var next-trade-id uint u1)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee

;; Asset status options
(define-constant ASSET-STATUS-AVAILABLE u1)
(define-constant ASSET-STATUS-IN-OFFER u2)
(define-constant ASSET-STATUS-IN-TRADE u3)
(define-constant ASSET-STATUS-TRADED u4)

;; Offer status options
(define-constant OFFER-STATUS-ACTIVE u1)
(define-constant OFFER-STATUS-ACCEPTED u2)
(define-constant OFFER-STATUS-COMPLETED u3)
(define-constant OFFER-STATUS-CANCELLED u4)
(define-constant OFFER-STATUS-EXPIRED u5)

;; Trade status options
(define-constant TRADE-STATUS-INITIATED u1)
(define-constant TRADE-STATUS-IN-ESCROW u2)
(define-constant TRADE-STATUS-COMPLETED u3)
(define-constant TRADE-STATUS-DISPUTED u4)
(define-constant TRADE-STATUS-CANCELLED u5)

;; Data Maps
(define-map assets
    { asset-id: uint }
    {
        owner: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        category: (string-ascii 50),
        value-estimate: uint,
        status: uint,
        created-at: uint,
        image-url: (optional (string-ascii 200))
    }
)

(define-map barter-offers
    { offer-id: uint }
    {
        creator: principal,
        offered-asset-id: uint,
        requested-title: (string-ascii 100),
        requested-description: (string-ascii 500),
        requested-category: (string-ascii 50),
        requested-value-min: uint,
        status: uint,
        created-at: uint,
        expires-at: uint,
        accepted-by: (optional principal),
        accepted-asset-id: (optional uint)
    }
)

(define-map trades
    { trade-id: uint }
    {
        offer-id: uint,
        party-a: principal,
        party-b: principal,
        asset-a-id: uint,
        asset-b-id: uint,
        status: uint,
        initiated-at: uint,
        completed-at: (optional uint),
        escrow-released: bool
    }
)

(define-map user-asset-counts
    { user: principal }
    { count: uint }
)

(define-map user-offer-counts
    { user: principal }
    { count: uint }
)

;; Private Functions
(define-private (increment-asset-count (user principal))
    (let ((current-count (default-to u0 (get count (map-get? user-asset-counts { user: user })))))
        (map-set user-asset-counts { user: user } { count: (+ current-count u1) })
        (ok true)
    )
)

(define-private (increment-offer-count (user principal))
    (let ((current-count (default-to u0 (get count (map-get? user-offer-counts { user: user })))))
        (map-set user-offer-counts { user: user } { count: (+ current-count u1) })
        (ok true)
    )
)

(define-private (is-asset-owner (asset-id uint) (user principal))
    (match (map-get? assets { asset-id: asset-id })
        asset-data (is-eq (get owner asset-data) user)
        false
    )
)

(define-private (is-offer-creator (offer-id uint) (user principal))
    (match (map-get? barter-offers { offer-id: offer-id })
        offer-data (is-eq (get creator offer-data) user)
        false
    )
)

(define-private (update-asset-status (asset-id uint) (new-status uint))
    (match (map-get? assets { asset-id: asset-id })
        asset-data
        (begin
            (map-set assets
                { asset-id: asset-id }
                (merge asset-data { status: new-status })
            )
            (ok true)
        )
        (err ERR-ASSET-NOT-FOUND)
    )
)

;; Public Functions

;; Create a new tradeable asset
(define-public (create-asset (title (string-ascii 100)) (description (string-ascii 500)) (category (string-ascii 50)) (value-estimate uint) (image-url (optional (string-ascii 200))))
    (let
        (
            (asset-id (var-get next-asset-id))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
        )
        (asserts! (> (len title) u0) (err u107))
        (asserts! (> (len description) u0) (err u108))
        (asserts! (> value-estimate u0) (err u109))
        
        (map-set assets
            { asset-id: asset-id }
            {
                owner: tx-sender,
                title: title,
                description: description,
                category: category,
                value-estimate: value-estimate,
                status: ASSET-STATUS-AVAILABLE,
                created-at: current-time,
                image-url: image-url
            }
        )
        
        (var-set next-asset-id (+ asset-id u1))
        (unwrap! (increment-asset-count tx-sender) (err u115))
        (ok asset-id)
    )
)

;; Create a barter offer
(define-public (create-offer (offered-asset-id uint) (requested-title (string-ascii 100)) (requested-description (string-ascii 500)) (requested-category (string-ascii 50)) (requested-value-min uint) (duration-blocks uint))
    (let
        (
            (offer-id (var-get next-offer-id))
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
            (expires-at (+ current-time duration-blocks))
        )
        (asserts! (is-asset-owner offered-asset-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (len requested-title) u0) (err u110))
        (asserts! (> requested-value-min u0) (err u111))
        (asserts! (> duration-blocks u0) (err u112))
        
        ;; Check asset is available
        (let ((asset-data (unwrap! (map-get? assets { asset-id: offered-asset-id }) ERR-ASSET-NOT-FOUND)))
            (asserts! (is-eq (get status asset-data) ASSET-STATUS-AVAILABLE) ERR-INVALID-STATUS)
        )
        
        (map-set barter-offers
            { offer-id: offer-id }
            {
                creator: tx-sender,
                offered-asset-id: offered-asset-id,
                requested-title: requested-title,
                requested-description: requested-description,
                requested-category: requested-category,
                requested-value-min: requested-value-min,
                status: OFFER-STATUS-ACTIVE,
                created-at: current-time,
                expires-at: expires-at,
                accepted-by: none,
                accepted-asset-id: none
            }
        )
        
        ;; Update asset status to in-offer
        (unwrap! (update-asset-status offered-asset-id ASSET-STATUS-IN-OFFER) (err u117))
        
        (var-set next-offer-id (+ offer-id u1))
        (unwrap! (increment-offer-count tx-sender) (err u116))
        (ok offer-id)
    )
)

;; Accept a barter offer
(define-public (accept-offer (offer-id uint) (asset-id uint))
    (let
        (
            (current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1))))
        )
        (asserts! (is-asset-owner asset-id tx-sender) ERR-NOT-AUTHORIZED)
        
        (match (map-get? barter-offers { offer-id: offer-id })
            offer-data
            (begin
                (asserts! (is-eq (get status offer-data) OFFER-STATUS-ACTIVE) ERR-INVALID-STATUS)
                (asserts! (< current-time (get expires-at offer-data)) ERR-OFFER-EXPIRED)
                (asserts! (not (is-eq (get creator offer-data) tx-sender)) ERR-INVALID-TRADE-PARTIES)
                
                ;; Check offered asset meets minimum value requirement
                (match (map-get? assets { asset-id: asset-id })
                    asset-data
                    (begin
                        (asserts! (is-eq (get status asset-data) ASSET-STATUS-AVAILABLE) ERR-INVALID-STATUS)
                        (asserts! (>= (get value-estimate asset-data) (get requested-value-min offer-data)) (err u113))
                        
                        ;; Update offer status
                        (map-set barter-offers
                            { offer-id: offer-id }
                            (merge offer-data {
                                status: OFFER-STATUS-ACCEPTED,
                                accepted-by: (some tx-sender),
                                accepted-asset-id: (some asset-id)
                            })
                        )
                        
                        ;; Update both asset statuses
                        (unwrap! (update-asset-status (get offered-asset-id offer-data) ASSET-STATUS-IN-TRADE) (err u118))
                        (unwrap! (update-asset-status asset-id ASSET-STATUS-IN-TRADE) (err u119))
                        
                        ;; Create trade record
                        (let ((trade-id (var-get next-trade-id)))
                            (map-set trades
                                { trade-id: trade-id }
                                {
                                    offer-id: offer-id,
                                    party-a: (get creator offer-data),
                                    party-b: tx-sender,
                                    asset-a-id: (get offered-asset-id offer-data),
                                    asset-b-id: asset-id,
                                    status: TRADE-STATUS-INITIATED,
                                    initiated-at: current-time,
                                    completed-at: none,
                                    escrow-released: false
                                }
                            )
                            (var-set next-trade-id (+ trade-id u1))
                            (ok trade-id)
                        )
                    )
                    ERR-ASSET-NOT-FOUND
                )
            )
            ERR-OFFER-NOT-FOUND
        )
    )
)

;; Complete a trade (both parties must confirm)
(define-public (complete-trade (trade-id uint))
    (match (map-get? trades { trade-id: trade-id })
        trade-data
        (begin
            ;; Only trade parties can complete
            (asserts! (or (is-eq tx-sender (get party-a trade-data)) (is-eq tx-sender (get party-b trade-data))) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status trade-data) TRADE-STATUS-INITIATED) ERR-INVALID-STATUS)
            
            (let ((current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1)))))
                ;; Update trade status
                (map-set trades
                    { trade-id: trade-id }
                    (merge trade-data {
                        status: TRADE-STATUS-COMPLETED,
                        completed-at: (some current-time),
                        escrow-released: true
                    })
                )
                
                ;; Update asset ownership and status
                (unwrap! (transfer-asset-ownership (get asset-a-id trade-data) (get party-b trade-data)) (err u120))
                (unwrap! (transfer-asset-ownership (get asset-b-id trade-data) (get party-a trade-data)) (err u121))
                
                ;; Update offer status
                (match (map-get? barter-offers { offer-id: (get offer-id trade-data) })
                    offer-data
                    (map-set barter-offers
                        { offer-id: (get offer-id trade-data) }
                        (merge offer-data { status: OFFER-STATUS-COMPLETED })
                    )
                    true
                )
                
                (ok true)
            )
        )
        ERR-OFFER-NOT-FOUND
    )
)

;; Transfer asset ownership
(define-private (transfer-asset-ownership (asset-id uint) (new-owner principal))
    (match (map-get? assets { asset-id: asset-id })
        asset-data
        (begin
            (map-set assets
                { asset-id: asset-id }
                (merge asset-data {
                    owner: new-owner,
                    status: ASSET-STATUS-TRADED
                })
            )
            (ok true)
        )
        ERR-ASSET-NOT-FOUND
    )
)

;; Cancel an offer (only creator can cancel)
(define-public (cancel-offer (offer-id uint))
    (match (map-get? barter-offers { offer-id: offer-id })
        offer-data
        (begin
            (asserts! (is-eq tx-sender (get creator offer-data)) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status offer-data) OFFER-STATUS-ACTIVE) ERR-INVALID-STATUS)
            
            ;; Update offer status
            (map-set barter-offers
                { offer-id: offer-id }
                (merge offer-data { status: OFFER-STATUS-CANCELLED })
            )
            
            ;; Make asset available again
            (unwrap! (update-asset-status (get offered-asset-id offer-data) ASSET-STATUS-AVAILABLE) (err u122))
            
            (ok true)
        )
        ERR-OFFER-NOT-FOUND
    )
)

;; Report a trade dispute
(define-public (report-dispute (trade-id uint) (reason (string-ascii 500)))
    (match (map-get? trades { trade-id: trade-id })
        trade-data
        (begin
            ;; Only trade parties can report disputes
            (asserts! (or (is-eq tx-sender (get party-a trade-data)) (is-eq tx-sender (get party-b trade-data))) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status trade-data) TRADE-STATUS-INITIATED) ERR-INVALID-STATUS)
            (asserts! (> (len reason) u0) (err u114))
            
            ;; Update trade status to disputed
            (map-set trades
                { trade-id: trade-id }
                (merge trade-data { status: TRADE-STATUS-DISPUTED })
            )
            
            (ok true)
        )
        ERR-OFFER-NOT-FOUND
    )
)

;; Update asset information (only owner)
(define-public (update-asset (asset-id uint) (title (string-ascii 100)) (description (string-ascii 500)) (category (string-ascii 50)) (value-estimate uint) (image-url (optional (string-ascii 200))))
    (match (map-get? assets { asset-id: asset-id })
        asset-data
        (begin
            (asserts! (is-eq tx-sender (get owner asset-data)) ERR-NOT-AUTHORIZED)
            (asserts! (is-eq (get status asset-data) ASSET-STATUS-AVAILABLE) ERR-INVALID-STATUS)
            (asserts! (> (len title) u0) (err u107))
            (asserts! (> (len description) u0) (err u108))
            (asserts! (> value-estimate u0) (err u109))
            
            (map-set assets
                { asset-id: asset-id }
                (merge asset-data {
                    title: title,
                    description: description,
                    category: category,
                    value-estimate: value-estimate,
                    image-url: image-url
                })
            )
            
            (ok true)
        )
        ERR-ASSET-NOT-FOUND
    )
)

;; Read-only Functions

;; Get asset information
(define-read-only (get-asset-info (asset-id uint))
    (map-get? assets { asset-id: asset-id })
)

;; Get offer information
(define-read-only (get-offer-info (offer-id uint))
    (map-get? barter-offers { offer-id: offer-id })
)

;; Get trade information
(define-read-only (get-trade-info (trade-id uint))
    (map-get? trades { trade-id: trade-id })
)

;; Get user asset count
(define-read-only (get-user-asset-count (user principal))
    (default-to u0 (get count (map-get? user-asset-counts { user: user })))
)

;; Get user offer count
(define-read-only (get-user-offer-count (user principal))
    (default-to u0 (get count (map-get? user-offer-counts { user: user })))
)

;; Get current asset ID (next ID to be assigned)
(define-read-only (get-next-asset-id)
    (var-get next-asset-id)
)

;; Get current offer ID (next ID to be assigned)
(define-read-only (get-next-offer-id)
    (var-get next-offer-id)
)

;; Get current trade ID (next ID to be assigned)
(define-read-only (get-next-trade-id)
    (var-get next-trade-id)
)

;; Check if user owns asset
(define-read-only (check-asset-ownership (asset-id uint) (user principal))
    (is-asset-owner asset-id user)
)

;; Check if user created offer
(define-read-only (check-offer-creator (offer-id uint) (user principal))
    (is-offer-creator offer-id user)
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

;; Check if offer is expired
(define-read-only (is-offer-expired (offer-id uint))
    (match (map-get? barter-offers { offer-id: offer-id })
        offer-data
        (let ((current-time (default-to u0 (get-stacks-block-info? time (- stacks-block-height u1)))))
            (>= current-time (get expires-at offer-data))
        )
        false
    )
)

;; Get all active offers for browsing (limited implementation)
(define-read-only (get-active-offers-count)
    ;; This would need to be implemented with a counter or iteration in a real application
    ;; For now, returns the next offer ID as an approximation
    (var-get next-offer-id)
)
