From: huanglicheng <a2071264258@gmail.com>
Date: Thu, 17 Dec 2026 10:04:24 +0800
Subject: [PATCH RFC net] bridge: match the leaving host when shortening the
 group timer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-bridge-m2u-leave-v1-1-458a646acccb@gmail.com>
X-B4-Tracking: v=1; b=H4sIACdDI2sC/yWMQQrCMBREr1JmbaAJasWt4AHciov8dNQvmkrSF
 qH07qa6fG+YNyEzKTP21YTEUbN2sYBdVQh3H2802haGq93WOtsYSdoW+3KDedKPNCLBSx12XDc
 blNs78aqfX/KM0/GwuMgel/+WB3kw9EsT8/wFFdcJSoAAAAA=
X-Change-ID: 20261217-bridge-m2u-leave-bbcab0c8e475
To: Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: bridge@lists.linux.dev, netdev@vger.kernel.org, 
 huanglicheng <a2071264258@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797473063; l=7768;
 i=a2071264258@gmail.com; s=kernel-bridge-20261217; h=from:subject:message-id;
 bh=uMN6X91clCvqbDUrcB4gWCqp4+9MRm2jGoTdENo4khc=;
 b=7Bxak17mGLhFnanpOpI7DSwv96Zeqln9jBkqtHrDjhe1MIWk7vuQRWu/W05UXJ4kEpjJryUp7
 7Rx5LwFpQwABhvWahOQkswL+2Te1NC9nZjXGWDjeVxZlJTEePJ9gbhc
X-Developer-Key: i=a2071264258@gmail.com; a=ed25519;
 pk=YCxLjS8qhsEAkciqhlYJqmehUp9V13HXprjDzOgjgjE=
X-Endpoint-Received: by B4 Relay for a2071264258@gmail.com/kernel-bridge-20261217 with auth_id=1903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With multicast-to-unicast enabled, a bridge can maintain multiple port
groups for the same multicast group and port, distinguished by source
MAC address.

The final loop in br_multicast_leave_group() only compares the port before
shortening a port group's timer. Unlike the preceding loop, it does not
use br_port_group_equal(). A Leave from one host can therefore shorten
an unrelated host's timer to the last-member interval. Without another
report, that unrelated host loses its membership prematurely.

Use br_port_group_equal() in the final loop as well. This matches the
leaving host when multicast-to-unicast is enabled and preserves the
port-only match when it is disabled.

This was investigated after multicast discovery failures were observed
on a deployed access point. Packet-capture analysis and code inspection
were assisted by a coding agent. A standalone network-namespace/veth
reproducer on Ubuntu kernel 7.0.0-42-generic confirmed that two IGMPv2
members with roughly 600 seconds remaining both fall to roughly two
seconds after only the second member sends a Leave. Both records then
expire. Fast leave was disabled; the bridge was its own querier.

The same reproducer was then run in an isolated QEMU VM using Linux
6.8.12 built from the locally available Ubuntu kernel source package.
Before the fix both entries expired. After applying only this condition
change and rebuilding with the same configuration, only A expired; B's
timer retained its original lifetime (596.38 seconds at the final check).
No kernel modifications or error injection were needed to reproduce the
bug before applying the proposed fix. Kernel selftests were not run.

The original multicast-to-unicast commit converted the earlier matching
loops to br_port_group_equal(), but left this final loop port-only.

Fixes: 6db6f0eae605 ("bridge: multicast to unicast")
Signed-off-by: huanglicheng <a2071264258@gmail.com>
---
RFC: this one-line fix has been built and runtime-tested on Linux 6.8.12
in QEMU, with the same configuration and reproducer before and after the
change. Reproduction on the unmodified Ubuntu 7.0.0-42-generic kernel
was also successful. Kernel selftests have not been run.

The patch is based on the current net.git tree at
c4d02c5edb1218ccb97c886b0ba2034689c677dc. It applies cleanly there.
Runtime testing was performed on Linux 6.8.12 as described above, not on
this current net.git revision.

The reproduction uses one bridge with snooping, querier and
multicast-to-unicast enabled on one veth port. Synthetic host B joins
239.10.0.10 first, then host A joins. Only A sends an IGMPv2 Leave.
B does not answer queries, so its timer should retain the original
membership lifetime rather than be shortened by A's departure.

Observed MDB timers:
  before A leaves:       599.59, 599.79 seconds
  0.2 s after A leaves:    1.79,   1.79 seconds
  3.2 s after A leaves:  no remaining entries

After the one-line fix (Linux 6.8.12 QEMU VM, same configuration):
  before A leaves:       599.59, 599.79 seconds
  0.2 s after A leaves:  599.38,   1.79 seconds
  3.2 s after A leaves:  596.38 seconds (one remaining entry)

Standalone reproducer (run as root; creates and removes an isolated
network namespace):

"""Send two synthetic IGMPv2 members through one isolated bridge port.

Run with sudo. Creates and removes only a uniquely named network namespace.
No production interface or network settings are changed.
"""
import os
from pathlib import Path
import socket
import struct
import subprocess
import sys
import time

def run(*args):
    return subprocess.check_output(args, text=True).strip()

def checksum(data):
    if len(data) % 2:
        data += b"\0"
    total = sum(struct.unpack("!%dH" % (len(data) // 2), data))
    while total >> 16:
        total = (total & 0xffff) + (total >> 16)
    return (~total) & 0xffff

def send(sock, mac, source, leave=False):
    group = socket.inet_aton("239.10.0.10")
    dest = socket.inet_aton("224.0.0.2") if leave else group
    igmp = struct.pack("!BBH4s", 0x17 if leave else 0x16, 0, 0, group)
    igmp = igmp[:2] + struct.pack("!H", checksum(igmp)) + igmp[4:]
    ip = struct.pack("!BBHHHBBH4s4s", 0x46, 0, 32, 0, 0, 1, 2, 0,
                     socket.inet_aton(source), dest) + bytes.fromhex("94040000")
    ip = ip[:10] + struct.pack("!H", checksum(ip)) + ip[12:]
    eth_dest = bytes.fromhex("01005e000002" if leave else "01005e0a000a")
    sock.send(eth_dest + bytes.fromhex(mac.replace(":", "")) + b"\x08\x00" + ip + igmp)

def child():
    sock = socket.socket(socket.AF_PACKET, socket.SOCK_RAW, socket.htons(0x0800))
    sock.bind(("tx", 0))

    def snapshot(label):
        print(label, run("bridge", "-s", "-d", "mdb", "show", "dev", "br0"),
              sep="\n", flush=True)

    # B is first on the per-group port list. A sends the Leave.
    send(sock, "02:00:00:00:00:0b", "192.0.2.11")
    time.sleep(0.2)
    send(sock, "02:00:00:00:00:0a", "192.0.2.10")
    time.sleep(0.2)
    snapshot("BEFORE LEAVE (B then A joined)")
    print("MDB JSON", run("bridge", "-j", "-s", "-d", "mdb", "show", "dev", "br0"), flush=True)
    send(sock, "02:00:00:00:00:0a", "192.0.2.10", leave=True)
    time.sleep(0.2)
    snapshot("0.2 SECONDS AFTER A LEAVES")
    time.sleep(3)
    snapshot("3.2 SECONDS AFTER A LEAVES (B should remain)")

def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--child":
        child()
        return
    if os.geteuid() != 0:
        sys.exit("Run with sudo; only an isolated network namespace is modified.")
    name = "m2u-leave-%d" % os.getpid()
    run("ip", "netns", "add", name)
    try:
        def ns(*args):
            return run("ip", "netns", "exec", name, *args)

        ns("sysctl", "-qw", "net.ipv6.conf.all.disable_ipv6=1")
        ns("sysctl", "-qw", "net.ipv6.conf.default.disable_ipv6=1")
        ns("ip", "link", "add", "br0", "type", "bridge",
           "mcast_snooping", "1", "mcast_querier", "1",
           "mcast_membership_interval", "60000")
        ns("ip", "addr", "add", "192.0.2.1/24", "dev", "br0")
        ns("ip", "link", "add", "rx", "type", "veth", "peer", "name", "tx")
        ns("ip", "link", "set", "dev", "rx", "master", "br0")
        ns("bridge", "link", "set", "dev", "rx", "mcast_to_unicast", "on", "fastleave", "off")
        for dev in ("lo", "br0", "rx", "tx"):
            ns("ip", "link", "set", "dev", dev, "up")
        print("KERNEL", run("uname", "-r"), flush=True)
        print("BRIDGE", ns("ip", "-d", "link", "show", "br0"), flush=True)
        print("PORT", ns("bridge", "-d", "link", "show", "dev", "rx"), flush=True)
        subprocess.run(["ip", "netns", "exec", name, sys.executable,
                        str(Path(__file__).resolve()), "--child"], check=True)
    finally:
        run("ip", "netns", "del", name)

if __name__ == "__main__":
    main()
---
 net/bridge/br_multicast.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/bridge/br_multicast.c b/net/bridge/br_multicast.c
index ae4fa050b..3ea377643 100644
--- a/net/bridge/br_multicast.c
+++ b/net/bridge/br_multicast.c
@@ -3833,7 +3833,7 @@ br_multicast_leave_group(struct net_bridge_mcast *brmctx,
 	for (p = mlock_dereference(mp->ports, brmctx->br);
 	     p != NULL;
 	     p = mlock_dereference(p->next, brmctx->br)) {
-		if (p->key.port != pmctx->port)
+		if (!br_port_group_equal(p, pmctx->port, src))
 			continue;
 
 		if (!hlist_unhashed(&p->mglist) &&

---
base-commit: c4d02c5edb1218ccb97c886b0ba2034689c677dc
change-id: 20261217-bridge-m2u-leave-bbcab0c8e475

Best regards,
--  
huanglicheng <a2071264258@gmail.com>

