.PHONY: init build up check report test down
init:
	./init.sh
build:
	docker compose build
up:
	./deploy.sh
check:
	./check.sh
report:
	./schedule.sh --run-report
test:
	bash tests/unit.sh
down:
	docker compose down
