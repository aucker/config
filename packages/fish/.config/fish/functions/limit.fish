function limit --description "Limit process to specific CPU cores"
    numactl -C 0,1,2 $argv
end
