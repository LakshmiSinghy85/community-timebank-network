;; Member Skills Directory Contract
;; Manages member profiles, skills, certifications, and service offerings

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-verified (err u105))

;; Data Variables
(define-data-var member-count uint u0)
(define-data-var service-category-count uint u0)

;; Data Maps

;; Member profile storage
(define-map members
  { member-id: principal }
  {
    name: (string-ascii 100),
    bio: (string-utf8 500),
    joined-at: uint,
    verified: bool,
    background-check: bool,
    total-services-offered: uint,
    rating-sum: uint,
    rating-count: uint,
    active: bool
  }
)

;; Member skills and services offered
(define-map member-skills
  { member-id: principal, skill-id: uint }
  {
    service-name: (string-utf8 200),
    category-id: uint,
    description: (string-utf8 500),
    requires-certification: bool,
    certified: bool,
    hourly-availability: uint,
    active: bool
  }
)

;; Service categories
(define-map service-categories
  { category-id: uint }
  {
    name: (string-utf8 100),
    description: (string-utf8 300),
    requires-background-check: bool,
    requires-insurance: bool,
    active: bool
  }
)

;; Member certifications and training
(define-map member-certifications
  { member-id: principal, cert-id: uint }
  {
    certification-name: (string-utf8 200),
    issuing-authority: (string-utf8 200),
    issue-date: uint,
    expiry-date: uint,
    verified: bool
  }
)

;; Accessibility accommodations
(define-map member-accommodations
  { member-id: principal }
  {
    mobility-accommodations: (string-utf8 300),
    communication-preferences: (string-utf8 300),
    special-requirements: (string-utf8 300),
    updated-at: uint
  }
)

;; Service ratings and reviews
(define-map service-ratings
  { member-id: principal, rating-id: uint }
  {
    reviewer: principal,
    skill-id: uint,
    rating: uint,
    review: (string-utf8 500),
    timestamp: uint
  }
)

;; Member availability schedules
(define-map availability-schedules
  { member-id: principal, day-of-week: uint }
  {
    available: bool,
    start-hour: uint,
    end-hour: uint,
    max-hours: uint
  }
)

;; Read-only functions

(define-read-only (get-member (member-id principal))
  (map-get? members { member-id: member-id })
)

(define-read-only (get-member-skill (member-id principal) (skill-id uint))
  (map-get? member-skills { member-id: member-id, skill-id: skill-id })
)

(define-read-only (get-service-category (category-id uint))
  (map-get? service-categories { category-id: category-id })
)

(define-read-only (get-member-certification (member-id principal) (cert-id uint))
  (map-get? member-certifications { member-id: member-id, cert-id: cert-id })
)

(define-read-only (get-member-accommodations (member-id principal))
  (map-get? member-accommodations { member-id: member-id })
)

(define-read-only (get-service-rating (member-id principal) (rating-id uint))
  (map-get? service-ratings { member-id: member-id, rating-id: rating-id })
)

(define-read-only (get-availability-schedule (member-id principal) (day-of-week uint))
  (map-get? availability-schedules { member-id: member-id, day-of-week: day-of-week })
)

(define-read-only (get-member-count)
  (ok (var-get member-count))
)

(define-read-only (get-member-average-rating (member-id principal))
  (match (map-get? members { member-id: member-id })
    member-data
      (if (> (get rating-count member-data) u0)
        (ok (/ (get rating-sum member-data) (get rating-count member-data)))
        (ok u0)
      )
    err-not-found
  )
)

;; Public functions

;; Register new member
(define-public (register-member (name (string-ascii 100)) (bio (string-utf8 500)))
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-none (map-get? members { member-id: member-id })) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    (map-set members
      { member-id: member-id }
      {
        name: name,
        bio: bio,
        joined-at: stacks-block-height,
        verified: false,
        background-check: false,
        total-services-offered: u0,
        rating-sum: u0,
        rating-count: u0,
        active: true
      }
    )
    (var-set member-count (+ (var-get member-count) u1))
    (ok member-id)
  )
)

;; Add skill/service offering
(define-public (add-member-skill 
    (skill-id uint)
    (service-name (string-utf8 200))
    (category-id uint)
    (description (string-utf8 500))
    (requires-certification bool)
    (certified bool)
    (hourly-availability uint)
  )
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-some (map-get? members { member-id: member-id })) err-not-found)
    (asserts! (is-none (map-get? member-skills { member-id: member-id, skill-id: skill-id })) err-already-exists)
    (map-set member-skills
      { member-id: member-id, skill-id: skill-id }
      {
        service-name: service-name,
        category-id: category-id,
        description: description,
        requires-certification: requires-certification,
        certified: certified,
        hourly-availability: hourly-availability,
        active: true
      }
    )
    (ok true)
  )
)

;; Create service category (owner only)
(define-public (create-service-category
    (name (string-utf8 100))
    (description (string-utf8 300))
    (requires-background-check bool)
    (requires-insurance bool)
  )
  (let
    (
      (category-id (+ (var-get service-category-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set service-categories
      { category-id: category-id }
      {
        name: name,
        description: description,
        requires-background-check: requires-background-check,
        requires-insurance: requires-insurance,
        active: true
      }
    )
    (var-set service-category-count category-id)
    (ok category-id)
  )
)

;; Add member certification
(define-public (add-certification
    (cert-id uint)
    (certification-name (string-utf8 200))
    (issuing-authority (string-utf8 200))
    (issue-date uint)
    (expiry-date uint)
  )
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-some (map-get? members { member-id: member-id })) err-not-found)
    (map-set member-certifications
      { member-id: member-id, cert-id: cert-id }
      {
        certification-name: certification-name,
        issuing-authority: issuing-authority,
        issue-date: issue-date,
        expiry-date: expiry-date,
        verified: false
      }
    )
    (ok true)
  )
)

;; Set member accommodations
(define-public (set-accommodations
    (mobility (string-utf8 300))
    (communication (string-utf8 300))
    (special (string-utf8 300))
  )
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-some (map-get? members { member-id: member-id })) err-not-found)
    (map-set member-accommodations
      { member-id: member-id }
      {
        mobility-accommodations: mobility,
        communication-preferences: communication,
        special-requirements: special,
        updated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Add service rating
(define-public (add-service-rating
    (member-id principal)
    (rating-id uint)
    (skill-id uint)
    (rating uint)
    (review (string-utf8 500))
  )
  (let
    (
      (reviewer tx-sender)
      (member-data (unwrap! (map-get? members { member-id: member-id }) err-not-found))
    )
    (asserts! (<= rating u5) err-invalid-input)
    (asserts! (> rating u0) err-invalid-input)
    (map-set service-ratings
      { member-id: member-id, rating-id: rating-id }
      {
        reviewer: reviewer,
        skill-id: skill-id,
        rating: rating,
        review: review,
        timestamp: stacks-block-height
      }
    )
    (map-set members
      { member-id: member-id }
      (merge member-data {
        rating-sum: (+ (get rating-sum member-data) rating),
        rating-count: (+ (get rating-count member-data) u1)
      })
    )
    (ok true)
  )
)

;; Set availability schedule
(define-public (set-availability
    (day-of-week uint)
    (available bool)
    (start-hour uint)
    (end-hour uint)
    (max-hours uint)
  )
  (let
    (
      (member-id tx-sender)
    )
    (asserts! (is-some (map-get? members { member-id: member-id })) err-not-found)
    (asserts! (< day-of-week u7) err-invalid-input)
    (asserts! (< start-hour u24) err-invalid-input)
    (asserts! (<= end-hour u24) err-invalid-input)
    (asserts! (< start-hour end-hour) err-invalid-input)
    (map-set availability-schedules
      { member-id: member-id, day-of-week: day-of-week }
      {
        available: available,
        start-hour: start-hour,
        end-hour: end-hour,
        max-hours: max-hours
      }
    )
    (ok true)
  )
)

;; Verify member (owner only)
(define-public (verify-member (member-id principal))
  (let
    (
      (member-data (unwrap! (map-get? members { member-id: member-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set members
      { member-id: member-id }
      (merge member-data { verified: true })
    )
    (ok true)
  )
)

;; Set background check status (owner only)
(define-public (set-background-check (member-id principal) (status bool))
  (let
    (
      (member-data (unwrap! (map-get? members { member-id: member-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set members
      { member-id: member-id }
      (merge member-data { background-check: status })
    )
    (ok true)
  )
)

;; Update member profile
(define-public (update-member-profile (name (string-ascii 100)) (bio (string-utf8 500)))
  (let
    (
      (member-id tx-sender)
      (member-data (unwrap! (map-get? members { member-id: member-id }) err-not-found))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (map-set members
      { member-id: member-id }
      (merge member-data {
        name: name,
        bio: bio
      })
    )
    (ok true)
  )
)

;; Toggle skill active status
(define-public (toggle-skill-status (skill-id uint))
  (let
    (
      (member-id tx-sender)
      (skill-data (unwrap! (map-get? member-skills { member-id: member-id, skill-id: skill-id }) err-not-found))
    )
    (map-set member-skills
      { member-id: member-id, skill-id: skill-id }
      (merge skill-data { active: (not (get active skill-data)) })
    )
    (ok true)
  )
)

;; title: member-skills-directory
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

