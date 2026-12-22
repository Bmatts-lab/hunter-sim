S=/e/Claude/hunter-godot/testkit
(T=400 bash $S/at.sh mph mp_host reserve=cascade "$@") & sleep 5; T=400 bash $S/at.sh mpc mp_client mp_addr=127.0.0.1 "$@"; wait
