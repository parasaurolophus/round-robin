#lang info
(define collection "round-robin")
(define deps '("base" "fifo"))
(define build-deps '("scribble-lib" "racket-doc" "rackunit-lib"))
(define scribblings '(("scribblings/round-robin.scrbl" ())))
(define pkg-desc "Demonstrate a basic cooperative multitasking system using continuations")
(define version "1.0")
(define pkg-authors '(parasaurolphus))
(define license 'MIT)
