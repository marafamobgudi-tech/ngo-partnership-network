;; NGO Partnership Network Smart Contract
;; A blockchain-based platform for transparent nonprofit collaboration

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-partner (err u105))
(define-constant err-insufficient-resources (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-partnership-inactive (err u108))
(define-constant err-project-closed (err u109))
(define-constant err-invalid-milestone (err u110))

;; Data Variables
(define-data-var organization-count uint u0)
(define-data-var partnership-count uint u0)
(define-data-var project-count uint u0)
(define-data-var resource-pool-count uint u0)
(define-data-var data-share-count uint u0)

;; Data Maps

;; Organization registry
(define-map organizations
  principal
  {
    name: (string-ascii 100),
    mission: (string-utf8 500),
    location: (string-ascii 100),
    focus-area: (string-ascii 100),
    registration-date: uint,
    active: bool,
    reputation-score: uint,
    total-partnerships: uint,
    total-projects: uint
  }
)

;; Partnership agreements
(define-map partnerships
  uint
  {
    org-one: principal,
    org-two: principal,
    scope: (string-utf8 500),
    objectives: (string-utf8 500),
    start-block: uint,
    end-block: uint,
    status: (string-ascii 20),
    active: bool,
    impact-score: uint
  }
)

;; Partnership lookup by organizations
(define-map org-partnerships
  { org: principal, partnership-id: uint }
  bool
)

;; Collaborative projects
(define-map projects
  uint
  {
    partnership-id: uint,
    title: (string-ascii 200),
    description: (string-utf8 1000),
    lead-org: principal,
    start-block: uint,
    target-block: uint,
    status: (string-ascii 20),
    total-milestones: uint,
    completed-milestones: uint,
    beneficiary-count: uint,
    budget: uint,
    spent: uint
  }
)

;; Project milestones
(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    title: (string-ascii 200),
    description: (string-utf8 500),
    target-block: uint,
    completed: bool,
    completed-block: uint,
    verified-by: (optional principal)
  }
)

;; Resource pools for partnerships
(define-map resource-pools
  uint
  {
    partnership-id: uint,
    total-contributed: uint,
    total-allocated: uint,
    available: uint,
    created-block: uint
  }
)

;; Resource contributions
(define-map contributions
  { pool-id: uint, contributor: principal }
  uint
)

;; Resource allocations
(define-map allocations
  { pool-id: uint, allocation-id: uint }
  {
    recipient: principal,
    amount: uint,
    purpose: (string-utf8 300),
    allocated-block: uint,
    approved: bool
  }
)

;; Data sharing permissions
(define-map data-shares
  uint
  {
    owner-org: principal,
    recipient-org: principal,
    data-type: (string-ascii 100),
    access-level: (string-ascii 20),
    granted-block: uint,
    expiry-block: uint,
    active: bool,
    access-count: uint
  }
)

;; Impact metrics
(define-map impact-metrics
  { org: principal, metric-id: uint }
  {
    metric-type: (string-ascii 100),
    value: uint,
    period-start: uint,
    period-end: uint,
    verified: bool
  }
)

;; Partnership impact aggregates
(define-map partnership-impact
  uint
  {
    total-beneficiaries: uint,
    total-resources-deployed: uint,
    projects-completed: uint,
    data-shares-active: uint,
    last-updated: uint
  }
)

;; Read-only functions

(define-read-only (get-organization (org principal))
  (map-get? organizations org)
)

(define-read-only (get-partnership (partnership-id uint))
  (map-get? partnerships partnership-id)
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-resource-pool (pool-id uint))
  (map-get? resource-pools pool-id)
)

(define-read-only (get-contribution (pool-id uint) (contributor principal))
  (default-to u0 (map-get? contributions { pool-id: pool-id, contributor: contributor }))
)

(define-read-only (get-data-share (share-id uint))
  (map-get? data-shares share-id)
)

(define-read-only (get-partnership-impact (partnership-id uint))
  (map-get? partnership-impact partnership-id)
)

(define-read-only (has-partnership (org principal) (partnership-id uint))
  (default-to false (map-get? org-partnerships { org: org, partnership-id: partnership-id }))
)

(define-read-only (get-organization-count)
  (var-get organization-count)
)

(define-read-only (get-partnership-count)
  (var-get partnership-count)
)

(define-read-only (get-project-count)
  (var-get project-count)
)

;; Public functions

;; Register a new nonprofit organization
(define-public (register-organization 
    (name (string-ascii 100))
    (mission (string-utf8 500))
    (location (string-ascii 100))
    (focus-area (string-ascii 100)))
  (let
    (
      (org-principal tx-sender)
    )
    (asserts! (is-none (map-get? organizations org-principal)) err-already-exists)
    (map-set organizations
      org-principal
      {
        name: name,
        mission: mission,
        location: location,
        focus-area: focus-area,
        registration-date: stacks-block-height,
        active: true,
        reputation-score: u50,
        total-partnerships: u0,
        total-projects: u0
      }
    )
    (var-set organization-count (+ (var-get organization-count) u1))
    (ok true)
  )
)

;; Update organization profile
(define-public (update-organization
    (mission (string-utf8 500))
    (location (string-ascii 100))
    (focus-area (string-ascii 100)))
  (let
    (
      (org-principal tx-sender)
      (org-data (unwrap! (map-get? organizations org-principal) err-not-found))
    )
    (map-set organizations
      org-principal
      (merge org-data {
        mission: mission,
        location: location,
        focus-area: focus-area
      })
    )
    (ok true)
  )
)

;; Create a partnership between two organizations
(define-public (create-partnership
    (partner principal)
    (scope (string-utf8 500))
    (objectives (string-utf8 500))
    (duration uint))
  (let
    (
      (org-one tx-sender)
      (partnership-id (+ (var-get partnership-count) u1))
      (org-one-data (unwrap! (map-get? organizations org-one) err-not-found))
      (org-two-data (unwrap! (map-get? organizations partner) err-not-found))
    )
    (asserts! (not (is-eq org-one partner)) err-invalid-partner)
    (asserts! (> duration u0) err-invalid-amount)
    (map-set partnerships
      partnership-id
      {
        org-one: org-one,
        org-two: partner,
        scope: scope,
        objectives: objectives,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration),
        status: "active",
        active: true,
        impact-score: u0
      }
    )
    (map-set org-partnerships { org: org-one, partnership-id: partnership-id } true)
    (map-set org-partnerships { org: partner, partnership-id: partnership-id } true)
    (map-set partnership-impact
      partnership-id
      {
        total-beneficiaries: u0,
        total-resources-deployed: u0,
        projects-completed: u0,
        data-shares-active: u0,
        last-updated: stacks-block-height
      }
    )
    (map-set organizations org-one (merge org-one-data { total-partnerships: (+ (get total-partnerships org-one-data) u1) }))
    (map-set organizations partner (merge org-two-data { total-partnerships: (+ (get total-partnerships org-two-data) u1) }))
    (var-set partnership-count partnership-id)
    (ok partnership-id)
  )
)

;; Update partnership status
(define-public (update-partnership-status (partnership-id uint) (new-status (string-ascii 20)))
  (let
    (
      (partnership (unwrap! (map-get? partnerships partnership-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (map-set partnerships
      partnership-id
      (merge partnership { status: new-status })
    )
    (ok true)
  )
)

;; Create a collaborative project
(define-public (create-project
    (partnership-id uint)
    (title (string-ascii 200))
    (description (string-utf8 1000))
    (duration uint)
    (budget uint))
  (let
    (
      (project-id (+ (var-get project-count) u1))
      (partnership (unwrap! (map-get? partnerships partnership-id) err-not-found))
      (lead-org tx-sender)
    )
    (asserts! (or (is-eq lead-org (get org-one partnership)) (is-eq lead-org (get org-two partnership))) err-unauthorized)
    (asserts! (get active partnership) err-partnership-inactive)
    (asserts! (> duration u0) err-invalid-amount)
    (map-set projects
      project-id
      {
        partnership-id: partnership-id,
        title: title,
        description: description,
        lead-org: lead-org,
        start-block: stacks-block-height,
        target-block: (+ stacks-block-height duration),
        status: "active",
        total-milestones: u0,
        completed-milestones: u0,
        beneficiary-count: u0,
        budget: budget,
        spent: u0
      }
    )
    (var-set project-count project-id)
    (ok project-id)
  )
)

;; Add milestone to project
(define-public (add-milestone
    (project-id uint)
    (milestone-id uint)
    (title (string-ascii 200))
    (description (string-utf8 500))
    (target-block uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get lead-org project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-closed)
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      {
        title: title,
        description: description,
        target-block: target-block,
        completed: false,
        completed-block: u0,
        verified-by: none
      }
    )
    (map-set projects
      project-id
      (merge project { total-milestones: (+ (get total-milestones project) u1) })
    )
    (ok true)
  )
)

;; Complete milestone
(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-invalid-milestone))
      (partnership (unwrap! (map-get? partnerships (get partnership-id project)) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (asserts! (not (get completed milestone)) err-invalid-status)
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        completed-block: stacks-block-height,
        verified-by: (some tx-sender)
      })
    )
    (map-set projects
      project-id
      (merge project { completed-milestones: (+ (get completed-milestones project) u1) })
    )
    (ok true)
  )
)

;; Create resource pool for partnership
(define-public (create-resource-pool (partnership-id uint))
  (let
    (
      (pool-id (+ (var-get resource-pool-count) u1))
      (partnership (unwrap! (map-get? partnerships partnership-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (asserts! (get active partnership) err-partnership-inactive)
    (map-set resource-pools
      pool-id
      {
        partnership-id: partnership-id,
        total-contributed: u0,
        total-allocated: u0,
        available: u0,
        created-block: stacks-block-height
      }
    )
    (var-set resource-pool-count pool-id)
    (ok pool-id)
  )
)

;; Contribute resources to pool
(define-public (contribute-resources (pool-id uint) (amount uint))
  (let
    (
      (pool (unwrap! (map-get? resource-pools pool-id) err-not-found))
      (partnership (unwrap! (map-get? partnerships (get partnership-id pool)) err-not-found))
      (current-contribution (get-contribution pool-id tx-sender))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set contributions
      { pool-id: pool-id, contributor: tx-sender }
      (+ current-contribution amount)
    )
    (map-set resource-pools
      pool-id
      (merge pool {
        total-contributed: (+ (get total-contributed pool) amount),
        available: (+ (get available pool) amount)
      })
    )
    (ok true)
  )
)

;; Allocate resources from pool
(define-public (allocate-resources
    (pool-id uint)
    (allocation-id uint)
    (recipient principal)
    (amount uint)
    (purpose (string-utf8 300)))
  (let
    (
      (pool (unwrap! (map-get? resource-pools pool-id) err-not-found))
      (partnership (unwrap! (map-get? partnerships (get partnership-id pool)) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (asserts! (>= (get available pool) amount) err-insufficient-resources)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set allocations
      { pool-id: pool-id, allocation-id: allocation-id }
      {
        recipient: recipient,
        amount: amount,
        purpose: purpose,
        allocated-block: stacks-block-height,
        approved: true
      }
    )
    (map-set resource-pools
      pool-id
      (merge pool {
        total-allocated: (+ (get total-allocated pool) amount),
        available: (- (get available pool) amount)
      })
    )
    (ok true)
  )
)

;; Grant data sharing permission
(define-public (grant-data-access
    (recipient-org principal)
    (data-type (string-ascii 100))
    (access-level (string-ascii 20))
    (duration uint))
  (let
    (
      (share-id (+ (var-get data-share-count) u1))
      (owner-org tx-sender)
    )
    (asserts! (is-some (map-get? organizations owner-org)) err-not-found)
    (asserts! (is-some (map-get? organizations recipient-org)) err-not-found)
    (asserts! (not (is-eq owner-org recipient-org)) err-invalid-partner)
    (map-set data-shares
      share-id
      {
        owner-org: owner-org,
        recipient-org: recipient-org,
        data-type: data-type,
        access-level: access-level,
        granted-block: stacks-block-height,
        expiry-block: (+ stacks-block-height duration),
        active: true,
        access-count: u0
      }
    )
    (var-set data-share-count share-id)
    (ok share-id)
  )
)

;; Revoke data sharing permission
(define-public (revoke-data-access (share-id uint))
  (let
    (
      (share (unwrap! (map-get? data-shares share-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner-org share)) err-unauthorized)
    (map-set data-shares
      share-id
      (merge share { active: false })
    )
    (ok true)
  )
)

;; Record data access
(define-public (record-data-access (share-id uint))
  (let
    (
      (share (unwrap! (map-get? data-shares share-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get recipient-org share)) err-unauthorized)
    (asserts! (get active share) err-invalid-status)
    (asserts! (< stacks-block-height (get expiry-block share)) err-invalid-status)
    (map-set data-shares
      share-id
      (merge share { access-count: (+ (get access-count share) u1) })
    )
    (ok true)
  )
)

;; Update project beneficiary count
(define-public (update-beneficiary-count (project-id uint) (count uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get lead-org project)) err-unauthorized)
    (map-set projects
      project-id
      (merge project { beneficiary-count: count })
    )
    (ok true)
  )
)

;; Update partnership impact metrics
(define-public (update-partnership-impact
    (partnership-id uint)
    (beneficiaries uint)
    (resources uint)
    (completed-projects uint))
  (let
    (
      (partnership (unwrap! (map-get? partnerships partnership-id) err-not-found))
      (impact (unwrap! (map-get? partnership-impact partnership-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get org-one partnership)) (is-eq tx-sender (get org-two partnership))) err-unauthorized)
    (map-set partnership-impact
      partnership-id
      {
        total-beneficiaries: (+ (get total-beneficiaries impact) beneficiaries),
        total-resources-deployed: (+ (get total-resources-deployed impact) resources),
        projects-completed: (+ (get projects-completed impact) completed-projects),
        data-shares-active: (get data-shares-active impact),
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Close project
(define-public (close-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get lead-org project)) err-unauthorized)
    (map-set projects
      project-id
      (merge project { status: "completed" })
    )
    (ok true)
  )
)

;; Update organization reputation
(define-public (update-reputation (org principal) (new-score uint))
  (let
    (
      (org-data (unwrap! (map-get? organizations org) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set organizations
      org
      (merge org-data { reputation-score: new-score })
    )
    (ok true)
  )
)

