From: Vincent Jardin <vjardin@free.fr>
Subject: [PATCH net 0/2] udp_tunnel: do not cache a route of another netns
 in tunnel metadata
Date: Sun, 13 Dec 2026 21:32:27 +0100
Message-Id: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-0-99ce1c07e215@free.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANsAH2sC/x2NwQrCMBAFf6Xs2UASSw7+isiSJk+7omtJ2iCU/
 rvB48Aws1NFEVS6DDsVNKny0Q7uNFCaoz5gJHcmb31w3p1Ne/KWF143VbwCvzOnmGawYtXKzRk
 7ItocJ4QxU88sBXf5/hdX6hbdjuMHhD6o0XcAAAA=
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193949; l=1044;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=4unZIQkTPyKKMLCKAtf9SqKk7EGDeAMbcIxvO5/jxtk=;
 b=0qG5FMuPeEWWphGDsYnlUHMgvPs4gsvRkAstpuXM64g2VkmTm2QotAavuc/lmPlsGFwHkTr3k
 zQ3NLdOHeFsAyB53wBgtLwZ+vWydjeqUNneTVgrRXmAlTMO7TDbNttu
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A UDP tunnel device (vxlan, geneve, bareudp) whose link netns is not its
own keeps, in metadata mode, the route to an IPv6 remote in the tunnel
metadata of tc or openvswitch, which outlives the link netns: KASAN then
reports a use-after-free in dst_destroy(), and the kernel can crash.

backport notes:
- udp_tunnel6_dst_lookup() is since v6.7: older trees need
  another patch

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
Vincent Jardin (2):
      udp_tunnel: do not cache a route of another netns in tunnel metadata
      selftests: net: test tunnel metadata after the link netns of a device

 net/ipv6/ip6_udp_tunnel.c                          | 21 ++++++
 tools/testing/selftests/net/Makefile               |  1 +
 tools/testing/selftests/net/udp_tunnel_md_netns.sh | 86 ++++++++++++++++++++++
 3 files changed, 108 insertions(+)
---
base-commit: 3caa9b7e43fc622e8edefb207a69941472b46570
change-id: 20261213-vj_udp_tunnel6_md_cache_netns_v1-04ea0dabe64d

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

