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
