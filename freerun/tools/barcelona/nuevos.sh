S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; rm -f tn_*.txt
(PASEO='Passeig de Lluís Companys' SALIDA=41.39057,2.18128,41.39105,2.18065 bash haz_zona.sh arc 41.3880 2.1796 41.3916 2.1850 1 > tn_arc.txt 2>&1; echo "FIN $?" >> tn_arc.txt) &
(SALIDA=41.40290,2.17330,41.40359,2.17435 bash haz_zona.sh sagrada_f 41.4020 2.1715 41.4052 2.1770 1 > tn_sagrada_f.txt 2>&1; echo "FIN $?" >> tn_sagrada_f.txt) &
wait
