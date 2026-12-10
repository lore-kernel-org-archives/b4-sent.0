From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH RFC net-next 0/2] ipv4/ipv6: ignore ICMP PMTU updates for
 local routes
Date: Thu, 10 Dec 2026 14:38:52 +0000
Message-Id: <20261210-local-route-icmp-pmtu-v1-0-7ea407a05d22@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSwrCMBRFt1Le2AdJkChOBRfgtDhI41UjbRLyk
 ULp3k11eO7nLJSRHDKduoUSPi674BvIXUf2ZfwT7O6NSQmlpZKCx2DNyCnU0io7RY5TqYwDzP6
 oBwOhqX1jwsPNP29P18t5yzwKe8yFbv9BrsMbtmx2WtcvfmJOz4oAAAA=
X-Change-ID: 20261210-local-route-icmp-pmtu-e7ea486bae06
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, Julian Anastasov <ja@ssi.bg>, 
 lvs-devel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796913537; l=2685;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=sHvsOUuwCfTwBaIVWl5XShvMpaDyk8GeaTxO4/HFD94=;
 b=YwLESDxgY5RIhA/H3mdZBhHLLAAs68Y9JNclcLdXV+erFsre5DaOL0mWhDwYt3mYPK8okp9Iq
 sDjvNebaDIYBFPzyK3sJwPZpdGHxswUDkBDkp8Gaf6MW6U1wH0FwOqq
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The socket-less PMTU handlers, ipv4_update_pmtu() and ip6_update_pmtu(),
apply the MTU from an ICMP error to the route for the destination of
the quoted packet. They do not check whether that route is local. So
any host that can reach another can lower the PMTU of the other host's
own addresses: 127.0.0.1 and addresses on lo for IPv4, and the host's
addresses and addresses on lo for IPv6 (not ::1). One error lasts
ip_rt_mtu_expires / ip6_rt_mtu_expires and the next one renews it.
With default sysctls this takes the MSS of new loopback TCP connections
from 32741 to 548 and makes DF UDP sends to 127.0.0.1 over 600 bytes
fail with EMSGSIZE; on IPv6 the local MSS goes from 32732 to 1208.

This is an RFC because commit 097576468448 ("ipv6: allow PMTU
exceptions to local routes") allows exceptions on local routes on
purpose, for IPVS with a local client and a tunnelled real server. As
far as I can tell IPVS creates those through dst->ops->update_pmtu(),
passes only outer tunnel headers to ipv4_update_pmtu() and does not
call ip6_update_pmtu(), so these patches leave it alone. Julian, is
there anything else that relies on the socket-less path for a local
route?

Testing: net-next 984c1923938c with and without this series, KASAN,
in a VM, network namespaces over veth. Forged errors come from a
second namespace.

                                                 without     with
  ICMP mtu 600 quoting 127.0.0.1 -> 127.0.0.1    mtu 600     no change
  ... quoting a /32 on lo                        mtu 600     no change
  ... quoting a remote destination (mtu 1300)    mtu 1300    mtu 1300
  ICMP mtu 1200 for a TCP flow, in-window seq    pmtu 1200   pmtu 1200
  PTB mtu 1280 quoting the host's own address    mtu 1280    no change
  ... quoting a /128 on lo                       mtu 1280    no change
  ... quoting a remote destination (mtu 1300)    mtu 1300    mtu 1300
  IPVS: local client -> VIP on lo, IPIP to a     VIP mtu     VIP mtu
  real server behind an MTU 1300 hop, 2 MiB      1280, ok    1280, ok

No KASAN, lockdep or WARN reports in either kernel. The series was
then rebased onto 71a58f7ebc7c; neither file changed in between.

Not tested: IPVS over IPv6, and why ::1 is not affected.

---
James Sawyer (2):
      ipv4: ignore ICMP PMTU updates for local routes
      ipv6: ignore ICMPv6 PMTU updates for local routes

 net/ipv4/route.c | 6 +++++-
 net/ipv6/route.c | 5 ++++-
 2 files changed, 9 insertions(+), 2 deletions(-)
---
base-commit: 71a58f7ebc7cdd7a9aa4de60749280058e1044a7
change-id: 20261210-local-route-icmp-pmtu-e7ea486bae06

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

