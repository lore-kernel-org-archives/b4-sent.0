From: Vincent Jardin <vjardin@free.fr>
Subject: [PATCH net-next 0/2] ip_tunnel: add a dst cache to the ip6
 lwtunnel state
Date: Sun, 13 Dec 2026 21:20:02 +0100
Message-Id: <20261213-vj_ip6_tun_dst_cache_v1-v1-0-46cc060776f6@free.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPL9HmsC/x3MQQrCMBBG4auUWRswI5TqVUSGmPy142IsSQyF0
 rsbXH6L93YqyIpCt2GnjKZFP9bhTwPFJdgLTlM38ZlHz/7i2lt0HaV+TVKpEkNcIM2758Rx4pA
 S5iv1es2Ydfuf72SozrBVehzHD/Q1Z75zAAAA
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193208; l=1538;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=Ty+BTT+ZDcddDMpBceZcoqwCp+mrskpiAJ7UZvkWnZU=;
 b=SrOsVePdo6aT3V1w4b6peRONH8Ua32RlyeEVK0c6DNPCpLVO5XkJcrL0Jy37XdIrj6NX2H0Ke
 Ce+mM3VJUVgBr2kuUwlNLMcXUHmY1M0KEQ4WWxw7HhrWtjHOuoAqReE
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The "encap ip6" lwtunnel state gets the dst cache that "encap ip" has:
a metadata UDP tunnel no longer looks up its IPv6 route per packet.

The selftest lwt_ip_dst_cache.sh counts the FIB lookups of a bareudp
tunnel for "encap ip" and "encap ip6", checks that a device that sends
from another netns fills no cache, that the tunnel follows a change of
its route, and that states with a filled cache are replaced and deleted.

Benchmarks:
                                      FIB lookups      time
  1000 pings, before                         2000     21 ms
  1000 pings, after                             2     16 ms
  20000 pings, 500 more IPv6 addresses
  on the path, before                       40000   1491 ms
  the same, after                               4    212 ms

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
Vincent Jardin (2):
      ip_tunnel: add a dst cache to the ip6 lwtunnel state
      selftests: net: test the dst cache of the ip lwtunnel states

 net/ipv4/ip_tunnel_core.c                       |   9 +
 net/ipv6/ip6_udp_tunnel.c                       |  28 +-
 tools/testing/selftests/net/Makefile            |   1 +
 tools/testing/selftests/net/config              |   2 +
 tools/testing/selftests/net/lwt_ip_dst_cache.sh | 425 ++++++++++++++++++++++++
 5 files changed, 464 insertions(+), 1 deletion(-)
---
base-commit: 5d3c93171e62a9892679b0c19d591533521a24bc
change-id: 20261213-vj_ip6_tun_dst_cache_v1-b82c82addef9

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

