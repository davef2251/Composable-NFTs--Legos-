(define-non-fungible-token composable-nft uint)

(define-data-var last-token-id uint u0)
(define-data-var contract-owner principal tx-sender)
(define-data-var temp-child-id uint u0)

(define-map token-metadata
  uint
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    image: (string-ascii 256),
    creator: principal
  }
)

(define-map token-composition
  uint
  {
    parent: (optional uint),
    children: (list 50 uint),
    is-composed: bool
  }
)

(define-map parent-child-relation
  { parent: uint, child: uint }
  bool
)

(define-map token-locks
  uint
  bool
)

(define-map token-operators
  { token-id: uint, operator: principal }
  bool
)

(define-map global-operators
  { owner: principal, operator: principal }
  bool
)

(define-map token-royalties
  uint
  {
    recipient: principal,
    percentage: uint
  }
)

(define-map royalty-earnings
  principal
  uint
)

(define-map token-sale-history
  uint
  {
    last-price: uint,
    total-sales: uint,
    total-volume: uint
  }
)

(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-already-composed (err u103))
(define-constant err-not-composed (err u104))
(define-constant err-cannot-self-compose (err u105))
(define-constant err-token-locked (err u106))
(define-constant err-max-children-reached (err u107))
(define-constant err-invalid-parent (err u108))
(define-constant err-child-not-found (err u109))
(define-constant err-not-authorized (err u110))
(define-constant err-batch-limit-exceeded (err u111))
(define-constant err-batch-data-mismatch (err u112))
(define-constant err-invalid-royalty (err u113))
(define-constant err-insufficient-payment (err u114))
(define-constant err-royalty-transfer-failed (err u115))

(define-read-only (get-last-token-id)
  (ok (var-get last-token-id))
)

(define-read-only (get-token-uri (token-id uint))
  (ok (some (get image (default-to 
    { name: "", description: "", image: "", creator: tx-sender }
    (map-get? token-metadata token-id)))))
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? composable-nft token-id))
)

(define-read-only (get-token-metadata (token-id uint))
  (ok (map-get? token-metadata token-id))
)

(define-read-only (get-token-composition (token-id uint))
  (ok (map-get? token-composition token-id))
)

(define-read-only (get-token-children (token-id uint))
  (ok (get children (default-to 
    { parent: none, children: (list), is-composed: false }
    (map-get? token-composition token-id))))
)

(define-read-only (get-token-parent (token-id uint))
  (ok (get parent (default-to 
    { parent: none, children: (list), is-composed: false }
    (map-get? token-composition token-id))))
)

(define-read-only (is-token-composed (token-id uint))
  (ok (get is-composed (default-to 
    { parent: none, children: (list), is-composed: false }
    (map-get? token-composition token-id))))
)

(define-read-only (is-token-locked (token-id uint))
  (ok (default-to false (map-get? token-locks token-id)))
)

(define-private (is-token-owner (token-id uint) (user principal))
  (is-eq (some user) (nft-get-owner? composable-nft token-id))
)

(define-private (is-authorized-operator (token-id uint) (operator principal))
  (let 
    (
      (owner (unwrap! (nft-get-owner? composable-nft token-id) false))
    )
    (or 
      (is-eq operator owner)
      (default-to false (map-get? token-operators { token-id: token-id, operator: operator }))
      (default-to false (map-get? global-operators { owner: owner, operator: operator }))
    )
  )
)

(define-private (lock-token (token-id uint))
  (map-set token-locks token-id true)
)

(define-private (unlock-token (token-id uint))
  (map-delete token-locks token-id)
)

(define-private (is-not-target-child (item uint))
  (not (is-eq item (var-get temp-child-id)))
)

(define-private (remove-child-from-list (target-child uint) (children-list (list 50 uint)))
  (begin
    (var-set temp-child-id target-child)
    (filter is-not-target-child children-list)
  )
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-token-owner token-id sender) err-not-token-owner)
    (asserts! (not (default-to false (map-get? token-locks token-id))) err-token-locked)
    (try! (nft-transfer? composable-nft token-id sender recipient))
    (ok true)
  )
)

(define-public (mint (recipient principal) (name (string-ascii 64)) (description (string-ascii 256)) (image (string-ascii 256)))
  (let 
    (
      (token-id (+ (var-get last-token-id) u1))
    )
    (try! (nft-mint? composable-nft token-id recipient))
    (map-set token-metadata token-id {
      name: name,
      description: description,
      image: image,
      creator: tx-sender
    })
    (map-set token-composition token-id {
      parent: none,
      children: (list),
      is-composed: false
    })
    (var-set last-token-id token-id)
    (ok token-id)
  )
)

(define-public (burn (token-id uint))
  (let 
    (
      (owner (unwrap! (nft-get-owner? composable-nft token-id) err-token-not-found))
      (composition (unwrap! (map-get? token-composition token-id) err-token-not-found))
    )
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (not (default-to false (map-get? token-locks token-id))) err-token-locked)
    (asserts! (is-eq (len (get children composition)) u0) err-already-composed)
    (try! (nft-burn? composable-nft token-id owner))
    (map-delete token-metadata token-id)
    (map-delete token-composition token-id)
    (map-delete token-locks token-id)
    (ok true)
  )
)

(define-public (compose (parent-id uint) (child-id uint))
  (let 
    (
      (parent-composition (unwrap! (map-get? token-composition parent-id) err-token-not-found))
      (child-composition (unwrap! (map-get? token-composition child-id) err-token-not-found))
      (parent-children (get children parent-composition))
      (child-parent (get parent child-composition))
    )
    (asserts! (is-authorized-operator parent-id tx-sender) err-not-authorized)
    (asserts! (is-authorized-operator child-id tx-sender) err-not-authorized)
    (asserts! (not (is-eq parent-id child-id)) err-cannot-self-compose)
    (asserts! (is-none child-parent) err-already-composed)
    (asserts! (< (len parent-children) u50) err-max-children-reached)
    (asserts! (not (default-to false (map-get? token-locks child-id))) err-token-locked)
    
    (map-set token-composition parent-id {
      parent: (get parent parent-composition),
      children: (unwrap! (as-max-len? (append parent-children child-id) u50) err-max-children-reached),
      is-composed: true
    })
    
    (map-set token-composition child-id {
      parent: (some parent-id),
      children: (get children child-composition),
      is-composed: (get is-composed child-composition)
    })
    
    (map-set parent-child-relation { parent: parent-id, child: child-id } true)
    (lock-token child-id)
    (ok true)
  )
)

(define-public (decompose (parent-id uint) (child-id uint))
  (let 
    (
      (parent-composition (unwrap! (map-get? token-composition parent-id) err-token-not-found))
      (child-composition (unwrap! (map-get? token-composition child-id) err-token-not-found))
      (parent-children (get children parent-composition))
      (child-parent (get parent child-composition))
      (updated-children (remove-child-from-list child-id parent-children))
    )
    (asserts! (is-authorized-operator parent-id tx-sender) err-not-authorized)
    (asserts! (is-some child-parent) err-not-composed)
    (asserts! (is-eq (some parent-id) child-parent) err-invalid-parent)
    (asserts! (default-to false (map-get? parent-child-relation { parent: parent-id, child: child-id })) err-child-not-found)
    
    (map-set token-composition parent-id {
      parent: (get parent parent-composition),
      children: updated-children,
      is-composed: (> (len updated-children) u0)
    })
    
    (map-set token-composition child-id {
      parent: none,
      children: (get children child-composition),
      is-composed: (get is-composed child-composition)
    })
    
    (map-delete parent-child-relation { parent: parent-id, child: child-id })
    (unlock-token child-id)
    (ok true)
  )
)

(define-public (decompose-all (parent-id uint))
  (let 
    (
      (parent-composition (unwrap! (map-get? token-composition parent-id) err-token-not-found))
      (parent-children (get children parent-composition))
    )
    (asserts! (is-authorized-operator parent-id tx-sender) err-not-authorized)
    (asserts! (get is-composed parent-composition) err-not-composed)
    
    (map-set token-composition parent-id {
      parent: (get parent parent-composition),
      children: (list),
      is-composed: false
    })
    
    (map decompose-child-helper parent-children)
    (ok true)
  )
)

(define-private (decompose-child-helper (child-id uint))
  (begin
    (map-set token-composition child-id {
      parent: none,
      children: (get children (default-to 
        { parent: none, children: (list), is-composed: false }
        (map-get? token-composition child-id))),
      is-composed: (get is-composed (default-to 
        { parent: none, children: (list), is-composed: false }
        (map-get? token-composition child-id)))
    })
    (unlock-token child-id)
  )
)

(define-read-only (get-direct-children-count (token-id uint))
  (ok (len (get children (default-to 
    { parent: none, children: (list), is-composed: false }
    (map-get? token-composition token-id)))))
)

(define-read-only (has-children (token-id uint))
  (ok (> (len (get children (default-to 
    { parent: none, children: (list), is-composed: false }
    (map-get? token-composition token-id)))) u0))
)

(define-read-only (get-composition-status (token-id uint))
  (let 
    (
      (composition (unwrap! (map-get? token-composition token-id) err-token-not-found))
    )
    (ok {
      parent: (get parent composition),
      children-count: (len (get children composition)),
      is-composed: (get is-composed composition),
      is-locked: (default-to false (map-get? token-locks token-id))
    })
  )
)

(define-public (approve-token-operator (token-id uint) (operator principal))
  (begin
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (map-set token-operators { token-id: token-id, operator: operator } true)
    (ok true)
  )
)

(define-public (revoke-token-operator (token-id uint) (operator principal))
  (begin
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (map-delete token-operators { token-id: token-id, operator: operator })
    (ok true)
  )
)

(define-public (approve-global-operator (operator principal))
  (begin
    (map-set global-operators { owner: tx-sender, operator: operator } true)
    (ok true)
  )
)

(define-public (revoke-global-operator (operator principal))
  (begin
    (map-delete global-operators { owner: tx-sender, operator: operator })
    (ok true)
  )
)

(define-read-only (is-approved-operator (token-id uint) (operator principal))
  (ok (is-authorized-operator token-id operator))
)

(define-read-only (is-approved-token-operator (token-id uint) (operator principal))
  (ok (default-to false (map-get? token-operators { token-id: token-id, operator: operator })))
)

(define-read-only (is-approved-global-operator (owner principal) (operator principal))
  (ok (default-to false (map-get? global-operators { owner: owner, operator: operator })))
)

(define-constant max-batch-size u20)

(define-private (batch-mint-helper (mint-data { recipient: principal, name: (string-ascii 64), description: (string-ascii 256), image: (string-ascii 256) }) (acc (response (list 20 uint) uint)))
  (match acc
    success-list (match (mint (get recipient mint-data) (get name mint-data) (get description mint-data) (get image mint-data))
                   token-id (ok (unwrap-panic (as-max-len? (append success-list token-id) u20)))
                   error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-mint (mint-requests (list 20 { recipient: principal, name: (string-ascii 64), description: (string-ascii 256), image: (string-ascii 256) })))
  (begin
    (asserts! (<= (len mint-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-mint-helper mint-requests (ok (list)))
  )
)

(define-private (batch-compose-helper (compose-data { parent-id: uint, child-id: uint }) (acc (response uint uint)))
  (match acc
    success-count (match (compose (get parent-id compose-data) (get child-id compose-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-compose (compose-requests (list 20 { parent-id: uint, child-id: uint })))
  (begin
    (asserts! (<= (len compose-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-compose-helper compose-requests (ok u0))
  )
)

(define-private (batch-decompose-helper (decompose-data { parent-id: uint, child-id: uint }) (acc (response uint uint)))
  (match acc
    success-count (match (decompose (get parent-id decompose-data) (get child-id decompose-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-decompose (decompose-requests (list 20 { parent-id: uint, child-id: uint })))
  (begin
    (asserts! (<= (len decompose-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-decompose-helper decompose-requests (ok u0))
  )
)

(define-private (batch-approve-helper (approve-data { token-id: uint, operator: principal }) (acc (response uint uint)))
  (match acc
    success-count (match (approve-token-operator (get token-id approve-data) (get operator approve-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-approve-operators (approve-requests (list 20 { token-id: uint, operator: principal })))
  (begin
    (asserts! (<= (len approve-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-approve-helper approve-requests (ok u0))
  )
)

(define-private (batch-revoke-helper (revoke-data { token-id: uint, operator: principal }) (acc (response uint uint)))
  (match acc
    success-count (match (revoke-token-operator (get token-id revoke-data) (get operator revoke-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-revoke-operators (revoke-requests (list 20 { token-id: uint, operator: principal })))
  (begin
    (asserts! (<= (len revoke-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-revoke-helper revoke-requests (ok u0))
  )
)

(define-private (batch-burn-helper (token-id uint) (acc (response uint uint)))
  (match acc
    success-count (match (burn token-id)
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-burn (token-ids (list 20 uint)))
  (begin
    (asserts! (<= (len token-ids) max-batch-size) err-batch-limit-exceeded)
    (fold batch-burn-helper token-ids (ok u0))
  )
)

(define-private (batch-transfer-helper (transfer-data { token-id: uint, sender: principal, recipient: principal }) (acc (response uint uint)))
  (match acc
    success-count (match (transfer (get token-id transfer-data) (get sender transfer-data) (get recipient transfer-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-transfer (transfer-requests (list 20 { token-id: uint, sender: principal, recipient: principal })))
  (begin
    (asserts! (<= (len transfer-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-transfer-helper transfer-requests (ok u0))
  )
)

(define-private (batch-metadata-helper (token-id uint) (acc (list 20 (optional { name: (string-ascii 64), description: (string-ascii 256), image: (string-ascii 256), creator: principal }))))
  (unwrap-panic (as-max-len? (append acc (map-get? token-metadata token-id)) u20))
)

(define-read-only (batch-get-metadata (token-ids (list 20 uint)))
  (ok (fold batch-metadata-helper token-ids (list)))
)

(define-private (batch-composition-helper (token-id uint) (acc (list 20 (optional { parent: (optional uint), children: (list 50 uint), is-composed: bool }))))
  (unwrap-panic (as-max-len? (append acc (map-get? token-composition token-id)) u20))
)

(define-read-only (batch-get-composition (token-ids (list 20 uint)))
  (ok (fold batch-composition-helper token-ids (list)))
)

(define-private (batch-status-helper (token-id uint) (acc (list 20 (response { parent: (optional uint), children-count: uint, is-composed: bool, is-locked: bool } uint))))
  (unwrap-panic (as-max-len? (append acc (get-composition-status token-id)) u20))
)

(define-read-only (batch-get-status (token-ids (list 20 uint)))
  (ok (fold batch-status-helper token-ids (list)))
)

(define-constant max-royalty-percentage u1000)
(define-constant royalty-basis-points u10000)

(define-public (set-token-royalty (token-id uint) (recipient principal) (percentage uint))
  (begin
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (<= percentage max-royalty-percentage) err-invalid-royalty)
    (map-set token-royalties token-id { recipient: recipient, percentage: percentage })
    (ok true)
  )
)

(define-public (update-royalty-recipient (token-id uint) (new-recipient principal))
  (let 
    (
      (royalty-info (unwrap! (map-get? token-royalties token-id) err-token-not-found))
    )
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (map-set token-royalties token-id { 
      recipient: new-recipient, 
      percentage: (get percentage royalty-info) 
    })
    (ok true)
  )
)

(define-public (update-royalty-percentage (token-id uint) (new-percentage uint))
  (let 
    (
      (royalty-info (unwrap! (map-get? token-royalties token-id) err-token-not-found))
    )
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (<= new-percentage max-royalty-percentage) err-invalid-royalty)
    (map-set token-royalties token-id { 
      recipient: (get recipient royalty-info), 
      percentage: new-percentage 
    })
    (ok true)
  )
)

(define-private (calculate-royalty-amount (price uint) (percentage uint))
  (/ (* price percentage) royalty-basis-points)
)

(define-public (transfer-with-royalty (token-id uint) (sender principal) (recipient principal) (price uint))
  (let 
    (
      (royalty-info (map-get? token-royalties token-id))
      (sale-history (default-to { last-price: u0, total-sales: u0, total-volume: u0 } 
                                 (map-get? token-sale-history token-id)))
    )
    (asserts! (is-token-owner token-id sender) err-not-token-owner)
    (asserts! (not (default-to false (map-get? token-locks token-id))) err-token-locked)
    
    (match royalty-info
      royalty-data 
        (let 
          (
            (royalty-amount (calculate-royalty-amount price (get percentage royalty-data)))
            (seller-amount (- price royalty-amount))
          )
          (asserts! (>= price royalty-amount) err-insufficient-payment)
          (if (> royalty-amount u0)
            (begin
              (try! (stx-transfer? royalty-amount tx-sender (get recipient royalty-data)))
              (map-set royalty-earnings 
                       (get recipient royalty-data) 
                       (+ (default-to u0 (map-get? royalty-earnings (get recipient royalty-data))) 
                          royalty-amount))
            )
            true
          )
          (if (> seller-amount u0)
            (try! (stx-transfer? seller-amount tx-sender sender))
            true
          )
          (try! (nft-transfer? composable-nft token-id sender recipient))
          (map-set token-sale-history token-id {
            last-price: price,
            total-sales: (+ (get total-sales sale-history) u1),
            total-volume: (+ (get total-volume sale-history) price)
          })
          (ok true)
        )
      (begin
        (if (> price u0)
          (try! (stx-transfer? price tx-sender sender))
          true
        )
        (try! (nft-transfer? composable-nft token-id sender recipient))
        (map-set token-sale-history token-id {
          last-price: price,
          total-sales: (+ (get total-sales sale-history) u1),
          total-volume: (+ (get total-volume sale-history) price)
        })
        (ok true)
      )
    )
  )
)

(define-read-only (get-token-royalty-info (token-id uint))
  (ok (map-get? token-royalties token-id))
)

(define-read-only (calculate-royalty (token-id uint) (price uint))
  (match (map-get? token-royalties token-id)
    royalty-info (ok (calculate-royalty-amount price (get percentage royalty-info)))
    (ok u0)
  )
)

(define-read-only (get-creator-earnings (creator principal))
  (ok (default-to u0 (map-get? royalty-earnings creator)))
)

(define-read-only (get-token-sale-history (token-id uint))
  (ok (map-get? token-sale-history token-id))
)

(define-read-only (get-token-sale-stats (token-id uint))
  (let 
    (
      (history (default-to { last-price: u0, total-sales: u0, total-volume: u0 } 
                           (map-get? token-sale-history token-id)))
    )
    (ok {
      last-price: (get last-price history),
      total-sales: (get total-sales history),
      total-volume: (get total-volume history),
      average-price: (if (> (get total-sales history) u0)
                       (/ (get total-volume history) (get total-sales history))
                       u0)
    })
  )
)

(define-private (batch-royalty-helper (royalty-data { token-id: uint, recipient: principal, percentage: uint }) (acc (response uint uint)))
  (match acc
    success-count (match (set-token-royalty (get token-id royalty-data) (get recipient royalty-data) (get percentage royalty-data))
                    success (ok (+ success-count u1))
                    error-val (err error-val))
    error-val (err error-val)
  )
)

(define-public (batch-set-royalties (royalty-requests (list 20 { token-id: uint, recipient: principal, percentage: uint })))
  (begin
    (asserts! (<= (len royalty-requests) max-batch-size) err-batch-limit-exceeded)
    (fold batch-royalty-helper royalty-requests (ok u0))
  )
)

(define-private (batch-earnings-helper (creator principal) (acc (list 20 { creator: principal, earnings: uint })))
  (unwrap-panic (as-max-len? 
    (append acc { 
      creator: creator, 
      earnings: (default-to u0 (map-get? royalty-earnings creator)) 
    }) 
    u20))
)

(define-read-only (batch-get-earnings (creators (list 20 principal)))
  (ok (fold batch-earnings-helper creators (list)))
)

(define-private (batch-sale-stats-helper (token-id uint) (acc (list 20 (response { last-price: uint, total-sales: uint, total-volume: uint, average-price: uint } uint))))
  (unwrap-panic (as-max-len? (append acc (get-token-sale-stats token-id)) u20))
)

(define-read-only (batch-get-sale-stats (token-ids (list 20 uint)))
  (ok (fold batch-sale-stats-helper token-ids (list)))
)

(define-constant err-not-listed (err u116))
(define-constant err-invalid-listing (err u117))
(define-constant err-self-purchase (err u118))
(define-constant err-invalid-price (err u119))

(define-map market-listings
  { token-id: uint }
  { seller: principal, price: uint }
)

(define-read-only (get-listing (token-id uint))
  (ok (map-get? market-listings { token-id: token-id }))
)

(define-read-only (is-listed (token-id uint))
  (ok (is-some (map-get? market-listings { token-id: token-id })))
)

(define-public (list-token (token-id uint) (price uint))
  (begin
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (not (default-to false (map-get? token-locks token-id))) err-token-locked)
    (map-set market-listings { token-id: token-id } { seller: tx-sender, price: price })
    (ok true)
  )
)

(define-public (cancel-listing (token-id uint))
  (let
    (
      (listing (unwrap! (map-get? market-listings { token-id: token-id }) err-not-listed))
    )
    (asserts! (is-eq (get seller listing) tx-sender) err-not-authorized)
    (map-delete market-listings { token-id: token-id })
    (ok true)
  )
)

(define-public (buy-listed-token (token-id uint))
  (let
    (
      (listing (unwrap! (map-get? market-listings { token-id: token-id }) err-not-listed))
      (seller (get seller listing))
      (price (get price listing))
      (current-owner (unwrap! (nft-get-owner? composable-nft token-id) err-token-not-found))
    )
    (asserts! (not (is-eq tx-sender seller)) err-self-purchase)
    (asserts! (is-eq current-owner seller) err-invalid-listing)
    (asserts! (not (default-to false (map-get? token-locks token-id))) err-token-locked)
    (try! (transfer-with-royalty token-id seller tx-sender price))
    (map-delete market-listings { token-id: token-id })
    (ok true)
  )
)

(define-constant err-metadata-frozen (err u120))

(define-map metadata-frozen
  uint
  bool
)

(define-read-only (is-metadata-frozen (token-id uint))
  (ok (default-to false (map-get? metadata-frozen token-id)))
)

(define-public (update-token-metadata (token-id uint) (name (string-ascii 64)) (description (string-ascii 256)) (image (string-ascii 256)))
  (let
    (
      (current (unwrap! (map-get? token-metadata token-id) err-token-not-found))
    )
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (not (default-to false (map-get? metadata-frozen token-id))) err-metadata-frozen)
    (map-set token-metadata token-id {
      name: name,
      description: description,
      image: image,
      creator: (get creator current)
    })
    (ok true)
  )
)

(define-public (freeze-token-metadata (token-id uint))
  (begin
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (map-set metadata-frozen token-id true)
    (ok true)
  )
)
