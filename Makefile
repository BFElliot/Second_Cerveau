# Second Cerveau : commandes de développement
# `make` ou `make help` pour la liste.

PROJECT   := SecondCerveau.xcodeproj
SCHEME    := SecondCerveau
BUNDLE_ID := com.ebourdet.SecondCerveau
DERIVED   := build/DerivedData
MAC_APP   := $(DERIVED)/Build/Products/Debug/SecondCerveau.app
IOS_APP   := $(DERIVED)/Build/Products/Debug-iphonesimulator/SecondCerveau.app

# Simulateur utilisé (liste : xcrun simctl list devices available)
SIM  ?= iPhone 17
# Arguments de lancement, ex. ARGS="-demo -tab rules"
ARGS ?=

ARCH := $(shell uname -m)
MAC_DEST := platform=macOS,arch=$(ARCH)
XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED)

SHELL := /bin/bash
.SHELLFLAGS := -o pipefail -c

.DEFAULT_GOAL := help
.PHONY: help setup project mac mac-demo iphone iphone-demo test clean

help: ## Affiche cette aide
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  \033[1mmake %-12s\033[0m %s\n", $$1, $$2}'

setup: ## Installe XcodeGen si besoin (Homebrew requis)
	@command -v xcodegen >/dev/null 2>&1 || brew install xcodegen
	@echo "XcodeGen $$(xcodegen --version)"

project: ## Génère SecondCerveau.xcodeproj depuis project.yml
	@command -v xcodegen >/dev/null 2>&1 || { echo "XcodeGen manquant : lance 'make setup'"; exit 1; }
	@xcodegen generate --quiet

mac: project ## Compile et lance l'app Mac (tes vraies données)
	$(XCODEBUILD) -quiet -destination '$(MAC_DEST)' CODE_SIGN_IDENTITY="-" build
	open -n $(MAC_APP) $(if $(ARGS),--args $(ARGS))

mac-demo: ## Lance l'app Mac avec des données d'exemple en mémoire (rien n'est enregistré)
	@$(MAKE) --no-print-directory mac ARGS="-inMemory -demo $(ARGS)"

iphone: project ## Compile et lance l'app dans le simulateur iPhone (SIM="iPhone 17")
	$(XCODEBUILD) -quiet -destination 'platform=iOS Simulator,name=$(SIM)' build
	@xcrun simctl boot "$(SIM)" 2>/dev/null || true
	@open -b com.apple.iphonesimulator 2>/dev/null \
		|| echo "Fenêtre du simulateur introuvable : l'app tourne quand même (ou lance-la depuis Xcode avec ⌘R)."
	xcrun simctl install "$(SIM)" $(IOS_APP)
	xcrun simctl launch "$(SIM)" $(BUNDLE_ID) $(ARGS)

iphone-demo: ## Simulateur iPhone avec des données d'exemple en mémoire
	@$(MAKE) --no-print-directory iphone ARGS="-inMemory -demo $(ARGS)"

test: project ## Lance les tests unitaires (sur Mac)
	@$(XCODEBUILD) -destination '$(MAC_DEST)' CODE_SIGN_IDENTITY="-" test 2>&1 \
		| grep -E "^(✔|✘)|: error:|\*\* TEST" | grep -vE "^✔ Test [a-zA-Z]+\(\) passed"

clean: ## Supprime les fichiers de compilation et le projet généré
	rm -rf build $(PROJECT)
