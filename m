From: Vincent Jardin <vjardin@free.fr>
Subject: [PATCH RFC net-next 0/2] vxlan: send the mark as GBP in collect
 metadata mode
Date: Mon, 21 Dec 2026 23:37:53 +0100
Message-Id: <20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEGqKWsC/x3MTQoCMQxA4asMWRsw8W9wK3gAt+KijukY0E5Ja
 ykMc3ery+8t3gxJTCXBsZvBpGjSKTTQqoPh6cIoqI9m4DXviZnQT4afmLKJe2OpLxdwvEdMNmA
 hdDu/6YkPW+oZ2iOaeK3//xUu59OvBckYpGa4LcsXvoYjy4AAAAA=
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Ido Schimmel <idosch@nvidia.com>, 
 Nikolay Aleksandrov <razor@blackwall.org>, 
 Matthieu Baerts <matttbe@kernel.org>, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892680; l=2134;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=o31o7z7v4R5gPT2tM5JI6Q60rgQPtIIKQRmvmAoGWA4=;
 b=A1fkCtC+InuqFcDdHey42Nk0t0Te8nLhEuykWVZYzeR77xpfY4kWJZ6Q6sZjNFf1gFabom38G
 d+TECzkEq3GAYmGtLoXd5dENNLU3vuVS74AI4YhEUkQ9r72dQbIVQcQ
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add micro segmentation using VXLAN GBP,so that the receiving VTEP can
filter properly.

Currently:

  device mode     remote and VNI from    group from
  - - - - - -     - - - - - - - - - -    - - - - - -
  classic, gbp    the device             the packet mark
  external, gbp   the route, encap ip    the VXLAN option of the route

It means that in collect metadata mode, a route is shared by every
local host that sends to its destination, and so is the group of its
VXLAN option.
Then two hosts behind the same VTEP, for instance in groups 100 and
200, that send to the same remote prefix get the same tunnel metadata.

Without this micro segmentation feature, the same goal could have been
done using:
- one routing table per group, with an ip rule per group and every
  route copied into each table with its own VXLAN option,
  so groups x routes entries
- a BPF program or Open vSwitch that rebuilds the tunnel metadata of
  each packet, which is no longer plain routing
- no group on the wire, with a policy that only the sender enforces

Patch 1: add IFLA_VXLAN_GBP_SRC: with VXLAN_GBP_SRC_MARK
Patch 2: adds a selftest

The iproute2 support of this option, "gbp_src mark", will be sent on
its own to iproute2-next. If missing, the selftest is skipped.

For Matthieu:
a branch with it and the uAPI header, for the CI:

  https://github.com/vjardin/iproute2/tree/vxlan-gbp-src-v1+uapi

---
Vincent Jardin (2):
      vxlan: add an option to send the mark as GBP in collect metadata mode
      selftests: net: test the GBP source of VXLAN devices

 drivers/net/vxlan/vxlan_core.c                    |  20 ++
 include/net/vxlan.h                               |   1 +
 include/uapi/linux/if_link.h                      |   8 +
 tools/testing/selftests/net/Makefile              |   1 +
 tools/testing/selftests/net/test_vxlan_gbp_src.sh | 257 ++++++++++++++++++++++
 5 files changed, 287 insertions(+)
---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261221-for-upstream-vxlan-gbp-src-v1-a5f381274182

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

