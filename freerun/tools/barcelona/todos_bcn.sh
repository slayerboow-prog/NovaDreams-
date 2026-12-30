S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; rm -f tb_*.txt
(bash haz.sh > tb_gotic.txt 2>&1; echo "FIN $?" >> tb_gotic.txt) &
(bash haz_forum.sh > tb_forum.txt 2>&1; echo "FIN $?" >> tb_forum.txt) &
(ESTILO=moderno HITO=hipercor ALT=alt_fabra.npz bash haz_zona.sh fabra 41.4268 2.1820 41.4317 2.1872 1 > tb_fabra.txt 2>&1; echo "FIN $?" >> tb_fabra.txt; bash haz_zona.sh macba 41.3822 2.1648 41.3846 2.1690 3 > tb_macba.txt 2>&1; echo "FIN $?" >> tb_macba.txt) &
(PASEO='la Rambla' bash haz_zona.sh rambla 41.3790 2.1712 41.3822 2.1760 3 > tb_rambla.txt 2>&1; echo "FIN $?" >> tb_rambla.txt) &
wait
