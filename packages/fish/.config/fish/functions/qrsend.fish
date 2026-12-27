function qrsend --description "Display text as QR code"
    if test (count $argv) -ne 1
        echo "No argument given"
        return
    end
    qrencode -o - $argv[1] | feh --geometry 500x500 --auto-zoom -
end
