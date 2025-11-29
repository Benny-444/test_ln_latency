#!/bin/bash
# Show Lightning Network peer latency (LND's measured ping times)

LNCLI="lncli --tlscertpath /data/lnd/tls.cert --macaroonpath /data/lnd/data/chain/bitcoin/mainnet/admin.macaroon"

echo "========================================"
echo "Lightning Network Peer Latency"
echo "$(date)"
echo "========================================"
echo ""

printf "%-30s %10s  %s\n" "PEER" "PING" "TYPE"
printf "%-30s %10s  %s\n" "----" "----" "----"

# Get peer data with pubkeys, then match to channel aliases
$LNCLI listpeers | jq -r '.peers[] | "\(.pub_key)|\(.ping_time)|\(.address)"' | while IFS='|' read -r pubkey ping_us address; do
    
    # Get alias from listchannels (more reliable than peer_alias)
    alias=$($LNCLI listchannels | jq -r --arg pk "$pubkey" '.channels[] | select(.remote_pubkey == $pk) | .peer_alias' | head -1)
    [ -z "$alias" ] && alias="${pubkey:0:12}..."
    
    # Convert microseconds to ms (with 2 decimal places)
    ping_ms=$(echo "scale=2; $ping_us / 1000" | bc)
    
    # Detect connection type
    if echo "$address" | grep -q "\.onion"; then
        conn_type="tor"
    else
        conn_type="clearnet"
    fi
    
    printf "%-30s %7s ms  %s\n" "${alias:0:30}" "$ping_ms" "$conn_type"

done | sort -t'm' -k1 -n

echo ""
echo "========================================"

# Summary stats
echo ""
$LNCLI listpeers | jq -r '.peers[].ping_time' | awk '
BEGIN { min=999999999; max=0; sum=0; count=0 }
{
    us = $1
    if (us < min) min = us
    if (us > max) max = us
    sum += us
    count++
}
END {
    if (count > 0) {
        printf "Peers: %d | Min: %.2f ms | Max: %.2f ms | Avg: %.2f ms\n", count, min/1000, max/1000, sum/count/1000
    }
}'
