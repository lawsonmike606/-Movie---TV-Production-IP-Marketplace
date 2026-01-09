;; Movie & TV Production IP Marketplace Smart Contract
;; A decentralized marketplace for buying, selling, and licensing intellectual property rights

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-not-for-sale (err u106))
(define-constant err-self-transfer (err u107))
(define-constant err-invalid-percentage (err u108))
(define-constant err-license-expired (err u109))
(define-constant err-already-licensed (err u110))
(define-constant err-invalid-duration (err u111))

;; Data Variables
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var ip-nonce uint u0)
(define-data-var license-nonce uint u0)
(define-data-var offer-nonce uint u0)

;; IP Types
(define-constant IP-TYPE-SCRIPT u1)
(define-constant IP-TYPE-CONCEPT u2)
(define-constant IP-TYPE-CHARACTER u3)
(define-constant IP-TYPE-FRANCHISE u4)
(define-constant IP-TYPE-MUSIC u5)

;; License Types
(define-constant LICENSE-EXCLUSIVE u1)
(define-constant LICENSE-NON-EXCLUSIVE u2)
(define-constant LICENSE-THEATRICAL u3)
(define-constant LICENSE-STREAMING u4)
(define-constant LICENSE-MERCHANDISING u5)

;; Data Maps
(define-map intellectual-properties
    uint
    {
        owner: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        ip-type: uint,
        metadata-uri: (string-ascii 256),
        price: uint,
        for-sale: bool,
        royalty-percentage: uint,
        created-at: uint,
        total-revenue: uint
    }
)

(define-map licenses
    uint
    {
        ip-id: uint,
        licensee: principal,
        licensor: principal,
        license-type: uint,
        price: uint,
        duration: uint,
        start-time: uint,
        end-time: uint,
        royalty-share: uint,
        is-active: bool
    }
)

(define-map offers
    uint
    {
        ip-id: uint,
        offeror: principal,
        amount: uint,
        is-active: bool,
        created-at: uint
    }
)

(define-map user-ip-count principal uint)
(define-map user-license-count principal uint)
(define-map ip-license-count uint uint)

;; Collaborative ownership for co-creators
(define-map ip-co-owners
    { ip-id: uint, owner: principal }
    { share-percentage: uint }
)

;; Revenue tracking
(define-map revenue-shares
    { ip-id: uint, owner: principal }
    { total-earned: uint }
)

;; Read-only functions

(define-read-only (get-ip (ip-id uint))
    (map-get? intellectual-properties ip-id)
)

(define-read-only (get-license (license-id uint))
    (map-get? licenses license-id)
)

(define-read-only (get-offer (offer-id uint))
    (map-get? offers offer-id)
)

(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

(define-read-only (get-user-ip-count (user principal))
    (default-to u0 (map-get? user-ip-count user))
)

(define-read-only (get-ip-co-owner-share (ip-id uint) (owner principal))
    (map-get? ip-co-owners { ip-id: ip-id, owner: owner })
)

(define-read-only (get-revenue-share (ip-id uint) (owner principal))
    (default-to { total-earned: u0 } 
        (map-get? revenue-shares { ip-id: ip-id, owner: owner }))
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-read-only (calculate-royalty (amount uint) (royalty-percentage uint))
    (/ (* amount royalty-percentage) u10000)
)

(define-read-only (is-license-valid (license-id uint) (current-time uint))
    (match (map-get? licenses license-id)
        license-data
            (and 
                (get is-active license-data)
                (>= current-time (get start-time license-data))
                (<= current-time (get end-time license-data))
            )
        false
    )
)

;; Public functions

;; Register new IP
(define-public (register-ip 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (ip-type uint)
    (metadata-uri (string-ascii 256))
    (price uint)
    (royalty-percentage uint))
    (let
        (
            (ip-id (+ (var-get ip-nonce) u1))
            (current-time stacks-block-height) ;; Using as timestamp proxy
        )
        (asserts! (<= royalty-percentage u5000) err-invalid-percentage) ;; Max 50%
        (asserts! (> price u0) err-invalid-price)
        
        (map-set intellectual-properties ip-id
            {
                owner: tx-sender,
                title: title,
                description: description,
                ip-type: ip-type,
                metadata-uri: metadata-uri,
                price: price,
                for-sale: true,
                royalty-percentage: royalty-percentage,
                created-at: current-time,
                total-revenue: u0
            }
        )
        
        (map-set user-ip-count tx-sender 
            (+ (get-user-ip-count tx-sender) u1))
        
        (var-set ip-nonce ip-id)
        (ok ip-id)
    )
)

;; Add co-owner to IP
(define-public (add-co-owner (ip-id uint) (co-owner principal) (share-percentage uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        (asserts! (<= share-percentage u10000) err-invalid-percentage)
        (asserts! (not (is-eq tx-sender co-owner)) err-self-transfer)
        
        (map-set ip-co-owners 
            { ip-id: ip-id, owner: co-owner }
            { share-percentage: share-percentage }
        )
        
        (ok true)
    )
)

;; Purchase IP outright
(define-public (purchase-ip (ip-id uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
            (price (get price ip-data))
            (owner (get owner ip-data))
            (platform-fee (calculate-platform-fee price))
            (seller-amount (- price platform-fee))
        )
        (asserts! (get for-sale ip-data) err-not-for-sale)
        (asserts! (not (is-eq tx-sender owner)) err-self-transfer)
        
        ;; Transfer payment
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        (try! (as-contract (stx-transfer? seller-amount tx-sender owner)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
        
        ;; Update ownership
        (map-set intellectual-properties ip-id
            (merge ip-data { 
                owner: tx-sender, 
                for-sale: false,
                total-revenue: (+ (get total-revenue ip-data) price)
            })
        )
        
        ;; Update counters
        (map-set user-ip-count owner
            (- (get-user-ip-count owner) u1))
        (map-set user-ip-count tx-sender
            (+ (get-user-ip-count tx-sender) u1))
        
        (ok true)
    )
)

;; Create license for IP
(define-public (create-license 
    (ip-id uint)
    (license-type uint)
    (price uint)
    (duration uint)
    (royalty-share uint)
    (current-time uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
            (license-id (+ (var-get license-nonce) u1))
            (owner (get owner ip-data))
            (platform-fee (calculate-platform-fee price))
            (licensor-amount (- price platform-fee))
        )
        (asserts! (not (is-eq tx-sender owner)) err-self-transfer)
        (asserts! (> duration u0) err-invalid-duration)
        (asserts! (<= royalty-share u10000) err-invalid-percentage)
        
        ;; Transfer license fee
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        (try! (as-contract (stx-transfer? licensor-amount tx-sender owner)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
        
        ;; Create license
        (map-set licenses license-id
            {
                ip-id: ip-id,
                licensee: tx-sender,
                licensor: owner,
                license-type: license-type,
                price: price,
                duration: duration,
                start-time: current-time,
                end-time: (+ current-time duration),
                royalty-share: royalty-share,
                is-active: true
            }
        )
        
        ;; Update counters
        (map-set user-license-count tx-sender
            (+ (default-to u0 (map-get? user-license-count tx-sender)) u1))
        (map-set ip-license-count ip-id
            (+ (default-to u0 (map-get? ip-license-count ip-id)) u1))
        
        ;; Update IP revenue
        (map-set intellectual-properties ip-id
            (merge ip-data { 
                total-revenue: (+ (get total-revenue ip-data) price)
            })
        )
        
        (var-set license-nonce license-id)
        (ok license-id)
    )
)

;; Make offer for IP
(define-public (make-offer (ip-id uint) (amount uint) (current-time uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
            (offer-id (+ (var-get offer-nonce) u1))
        )
        (asserts! (> amount u0) err-invalid-price)
        (asserts! (not (is-eq tx-sender (get owner ip-data))) err-self-transfer)
        
        ;; Lock funds in escrow
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set offers offer-id
            {
                ip-id: ip-id,
                offeror: tx-sender,
                amount: amount,
                is-active: true,
                created-at: current-time
            }
        )
        
        (var-set offer-nonce offer-id)
        (ok offer-id)
    )
)

;; Accept offer
(define-public (accept-offer (offer-id uint))
    (let
        (
            (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
            (ip-id (get ip-id offer-data))
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
            (amount (get amount offer-data))
            (offeror (get offeror offer-data))
            (platform-fee (calculate-platform-fee amount))
            (seller-amount (- amount platform-fee))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        (asserts! (get is-active offer-data) err-not-found)
        
        ;; Transfer payment from escrow
        (try! (as-contract (stx-transfer? seller-amount tx-sender tx-sender)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
        
        ;; Transfer ownership
        (map-set intellectual-properties ip-id
            (merge ip-data { 
                owner: offeror,
                for-sale: false,
                total-revenue: (+ (get total-revenue ip-data) amount)
            })
        )
        
        ;; Deactivate offer
        (map-set offers offer-id
            (merge offer-data { is-active: false })
        )
        
        ;; Update counters
        (map-set user-ip-count tx-sender
            (- (get-user-ip-count tx-sender) u1))
        (map-set user-ip-count offeror
            (+ (get-user-ip-count offeror) u1))
        
        (ok true)
    )
)

;; Cancel offer
(define-public (cancel-offer (offer-id uint))
    (let
        (
            (offer-data (unwrap! (map-get? offers offer-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get offeror offer-data)) err-unauthorized)
        (asserts! (get is-active offer-data) err-not-found)
        
        ;; Return escrowed funds
        (try! (as-contract (stx-transfer? (get amount offer-data) tx-sender (get offeror offer-data))))
        
        ;; Deactivate offer
        (map-set offers offer-id
            (merge offer-data { is-active: false })
        )
        
        (ok true)
    )
)

;; Update IP price
(define-public (update-ip-price (ip-id uint) (new-price uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        (asserts! (> new-price u0) err-invalid-price)
        
        (map-set intellectual-properties ip-id
            (merge ip-data { price: new-price })
        )
        
        (ok true)
    )
)

;; Toggle IP for sale status
(define-public (toggle-for-sale (ip-id uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        
        (map-set intellectual-properties ip-id
            (merge ip-data { for-sale: (not (get for-sale ip-data)) })
        )
        
        (ok true)
    )
)

;; Revoke license (by licensor only)
(define-public (revoke-license (license-id uint))
    (let
        (
            (license-data (unwrap! (map-get? licenses license-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get licensor license-data)) err-unauthorized)
        (asserts! (get is-active license-data) err-not-found)
        
        (map-set licenses license-id
            (merge license-data { is-active: false })
        )
        
        (ok true)
    )
)

;; Distribute revenue to co-owners
(define-public (distribute-revenue (ip-id uint) (total-amount uint))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        
        ;; This is a simplified version - in production, you'd iterate through all co-owners
        ;; For now, just record the distribution
        (map-set revenue-shares
            { ip-id: ip-id, owner: tx-sender }
            { total-earned: (+ 
                (get total-earned (get-revenue-share ip-id tx-sender))
                total-amount)
            }
        )
        
        (ok true)
    )
)

;; Admin function to update platform fee
(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-percentage) ;; Max 10%
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

;; Transfer IP to new owner (gift/transfer without payment)
(define-public (transfer-ip (ip-id uint) (new-owner principal))
    (let
        (
            (ip-data (unwrap! (map-get? intellectual-properties ip-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner ip-data)) err-unauthorized)
        (asserts! (not (is-eq tx-sender new-owner)) err-self-transfer)
        
        (map-set intellectual-properties ip-id
            (merge ip-data { owner: new-owner })
        )
        
        ;; Update counters
        (map-set user-ip-count tx-sender
            (- (get-user-ip-count tx-sender) u1))
        (map-set user-ip-count new-owner
            (+ (get-user-ip-count new-owner) u1))
        
        (ok true)
    )
)
