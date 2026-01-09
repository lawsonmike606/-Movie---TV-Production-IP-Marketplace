;; IP Marketplace Test Suite

;; Test accounts
(define-constant deployer tx-sender)
(define-constant creator-1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
(define-constant creator-2 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5)
(define-constant buyer-1 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
(define-constant buyer-2 'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC)

;; Test 1: Register IP
(define-public (test-register-ip)
    (let
        (
            (result (contract-call? .ip-marketplace register-ip
                "The Next Blockbuster"
                u"An epic sci-fi screenplay about blockchain in space"
                u1 ;; Script type
                "ipfs://QmX123abc"
                u1000000 ;; 1 STX
                u1000 ;; 10% royalty
            ))
        )
        (print { test: "register-ip", result: result })
        result
    )
)

;; Test 2: Register IP with invalid royalty (should fail)
(define-public (test-register-ip-invalid-royalty)
    (let
        (
            (result (contract-call? .ip-marketplace register-ip
                "Bad Royalty IP"
                u"This should fail"
                u1
                "ipfs://QmX123def"
                u1000000
                u6000 ;; 60% royalty - exceeds max
            ))
        )
        (print { test: "register-ip-invalid-royalty", result: result })
        result
    )
)

;; Test 3: Add co-owner
(define-public (test-add-co-owner)
    (let
        (
            (register-result (try! (contract-call? .ip-marketplace register-ip
                "Collaborative Project"
                u"A project with multiple owners"
                u2
                "ipfs://QmX123ghi"
                u2000000
                u1500
            )))
            (add-result (contract-call? .ip-marketplace add-co-owner
                register-result
                creator-2
                u3000 ;; 30% share
            ))
        )
        (print { test: "add-co-owner", ip-id: register-result, result: add-result })
        add-result
    )
)

;; Test 4: Purchase IP
(define-public (test-purchase-ip)
    (begin
        ;; First register an IP
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "For Sale Script"
                    u"A script ready to be purchased"
                    u1
                    "ipfs://QmX123jkl"
                    u500000
                    u1000
                )))
            )
            (print { test: "purchase-ip-setup", ip-id: ip-id })
            
            ;; Now attempt to purchase (would need to be called by different principal)
            (let
                (
                    (purchase-result (contract-call? .ip-marketplace purchase-ip ip-id))
                )
                (print { test: "purchase-ip", result: purchase-result })
                purchase-result
            )
        )
    )
)

;; Test 5: Create license
(define-public (test-create-license)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Licensable Content"
                    u"Content available for licensing"
                    u4
                    "ipfs://QmX123mno"
                    u1000000
                    u2000
                )))
                (current-time stacks-block-height)
            )
            (print { test: "create-license-setup", ip-id: ip-id })
            
            ;; Create license (would need different principal)
            (let
                (
                    (license-result (contract-call? .ip-marketplace create-license
                        ip-id
                        u2 ;; Non-exclusive license
                        u100000 ;; License fee
                        u52560 ;; Duration (approx 1 year in blocks)
                        u500 ;; 5% royalty share
                        current-time
                    ))
                )
                (print { test: "create-license", result: license-result })
                license-result
            )
        )
    )
)

;; Test 6: Make offer
(define-public (test-make-offer)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Hot Property"
                    u"Everyone wants this IP"
                    u3
                    "ipfs://QmX123pqr"
                    u3000000
                    u1200
                )))
                (current-time stacks-block-height)
            )
            (print { test: "make-offer-setup", ip-id: ip-id })
            
            ;; Make offer (would need different principal with funds)
            (let
                (
                    (offer-result (contract-call? .ip-marketplace make-offer
                        ip-id
                        u2500000 ;; Offer amount
                        current-time
                    ))
                )
                (print { test: "make-offer", result: offer-result })
                offer-result
            )
        )
    )
)

;; Test 7: Update IP price
(define-public (test-update-price)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Price Change Test"
                    u"Testing price updates"
                    u1
                    "ipfs://QmX123stu"
                    u1000000
                    u1000
                )))
            )
            (print { test: "update-price-setup", ip-id: ip-id })
            
            (let
                (
                    (update-result (contract-call? .ip-marketplace update-ip-price
                        ip-id
                        u1500000 ;; New price
                    ))
                )
                (print { test: "update-price", result: update-result })
                update-result
            )
        )
    )
)

;; Test 8: Toggle for sale
(define-public (test-toggle-for-sale)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Toggle Test"
                    u"Testing sale status toggle"
                    u2
                    "ipfs://QmX123vwx"
                    u800000
                    u1500
                )))
            )
            (print { test: "toggle-setup", ip-id: ip-id })
            
            (let
                (
                    (toggle-result (contract-call? .ip-marketplace toggle-for-sale ip-id))
                )
                (print { test: "toggle-for-sale", result: toggle-result })
                toggle-result
            )
        )
    )
)

;; Test 9: Transfer IP (gift)
(define-public (test-transfer-ip)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Gift IP"
                    u"To be transferred"
                    u1
                    "ipfs://QmX123yz"
                    u500000
                    u800
                )))
            )
            (print { test: "transfer-setup", ip-id: ip-id })
            
            (let
                (
                    (transfer-result (contract-call? .ip-marketplace transfer-ip
                        ip-id
                        creator-2
                    ))
                )
                (print { test: "transfer-ip", result: transfer-result })
                transfer-result
            )
        )
    )
)

;; Test 10: Get IP details
(define-public (test-get-ip)
    (begin
        (let
            (
                (ip-id (try! (contract-call? .ip-marketplace register-ip
                    "Query Test"
                    u"Testing read functions"
                    u5
                    "ipfs://QmX123aaa"
                    u1200000
                    u900
                )))
            )
            (let
                (
                    (ip-details (contract-call? .ip-marketplace get-ip ip-id))
                )
                (print { test: "get-ip", ip-id: ip-id, details: ip-details })
                (ok ip-details)
            )
        )
    )
)

;; Test 11: Calculate fees
(define-public (test-calculate-fees)
    (let
        (
            (amount u1000000)
            (platform-fee (contract-call? .ip-marketplace calculate-platform-fee amount))
            (royalty (contract-call? .ip-marketplace calculate-royalty amount u1500))
        )
        (print { 
            test: "calculate-fees", 
            amount: amount,
            platform-fee: platform-fee,
            royalty-15-percent: royalty
        })
        (ok { platform-fee: platform-fee, royalty: royalty })
    )
)

;; Test 12: Update platform fee (admin only)
(define-public (test-update-platform-fee)
    (let
        (
            (result (contract-call? .ip-marketplace update-platform-fee u300))
        )
        (print { test: "update-platform-fee", result: result })
        result
    )
)

;; Run all tests
(define-public (run-all-tests)
    (begin
        (print "=== Starting IP Marketplace Test Suite ===")
        
        (try! (test-register-ip))
        (print "Test 1 passed: Register IP")
        
        (try! (test-add-co-owner))
        (print "Test 3 passed: Add Co-owner")
        
        (try! (test-update-price))
        (print "Test 7 passed: Update Price")
        
        (try! (test-toggle-for-sale))
        (print "Test 8 passed: Toggle For Sale")
        
        (try! (test-transfer-ip))
        (print "Test 9 passed: Transfer IP")
        
        (try! (test-get-ip))
        (print "Test 10 passed: Get IP")
        
        (try! (test-calculate-fees))
        (print "Test 11 passed: Calculate Fees")
        
        (try! (test-update-platform-fee))
        (print "Test 12 passed: Update Platform Fee")
        
        (print "=== All Tests Completed ===")
        (ok true)
    )
)
