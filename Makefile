# Entry points for the scripts in this repo, so tooling that looks for a
# declared command finds one without a package.json.
.PHONY: validate test test-deprecated

validate:
	./validate.sh

test:
	./plugins/jz/hooks/test-hooks.sh

# The deprecated set ships with no install, so its suites run on request only.
test-deprecated:
	./hooks-deprecated/test-compaction.sh
	./skills-deprecated/factory/scripts/test-factory.sh
	./skills-deprecated/coordinate/scripts/test-coordinate.sh
