From: MiaoMing Chen <miaomingc@proton.me>
Subject: [PATCH net 0/2] ipv6: preserve local and anycast routes during
 prefix updates
Date: Thu, 17 Dec 2026 01:36:33 +0800
Message-Id: <20261217-fix-ipv6-prefix-route-type-v1-0-069e2edcc502@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBREr0L+2p/QYkr1KoYF4hS/i9K0hWAId
 7fIbt7k5W2UEAWJ7tVGEYskmXwBdaloePd+BMurMOlaG6VVy05WlrAYDhHHjtOcwfkbwDfXams
 b01t3pRI4jX/8QR6ZuvNM8/ODIR9Z2vcft4bqioMAAAA=
X-Change-ID: 20261217-fix-ipv6-prefix-route-type-9f728836a8f4
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: David Ahern <dsahern@gmail.com>, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, MiaoMing Chen <miaomingc@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2139; i=miaomingc@proton.me;
 h=from:subject:message-id; bh=ACydHNFBG7g7mE7V3kfyp87p8KcDExBpcCCFN9XjIeQ=;
 b=owGbwMvMwCV2o5rjz5/PbDsYT6slMWQrnVGO5rBwWXtZX/KP0qr1BhFeLjm1mnFH1wdwu38P9
 zO/7vK4YyILgxgXg6WYIsvzZ2vb07qyt8XsdimDmcPKBDJEWqSBAQhYGPhyE/NKjXSM9Ey1DfUM
 gQwdIwYuTgGYap4JDP9sQjdxt3xq5336Y/6loiB7q5KNmcm8p0KfPVJ+bCXNeG8pI8PPjg/vFTR
 apjWrZX0wfPvxzLLLNT51j679WflwU83cxmAWAA==
X-Developer-Key: i=miaomingc@proton.me; a=openpgp;
 fpr=1FED23DDE64C59FA8A4433877AECF455131801AB
X-Endpoint-Received: by B4 Relay for miaomingc@proton.me/default with auth_id=1901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

I traced Magic DNS timeouts in Rayfish to the loss of an IPv6 local
route when the application assigned the same /128 to its TUN device
a second time. The address remained configured, but incoming packets
for it were no longer delivered locally.

The original bug report and userspace workaround are available at:

  https://github.com/rayfish/rayfish/issues/308
  https://github.com/rayfish/rayfish/pull/309

The same problem affects devices in a VRF. When host and prefix routes
share a table, addrconf can also remove a subnet-router anycast route
when deleting a peer. Testing the parent of 4832c30d5458 and the commit
itself confirmed the regression for peer deletion and for switching
an existing address to noprefixroute.

Patch 1 restricts prefix route lookup to unicast entries. Patch 2
exercises the three cases in fib_tests.sh on a dummy device and, when
available, a device in a VRF.

I tested the series in QEMU/KVM with and without IPv6 multiple tables.
Before the fix, five of six new checks failed on both the single-table
kernel and the VRF device. All 18 new checks passed after the fix, as
did the selected address metric, address deletion and VRF source
address tests.

I built the series on x86-64 with GCC 16.2.1 and W=1, with
CONFIG_WERROR disabled. Both allyesconfig and allmodconfig builds
completed without new warnings compared with the net base.

I used Codex to help trace the regression,I personally reviewed all
changes and verified the fix and test results.

Thanks,
MiaoMing

Signed-off-by: MiaoMing Chen <miaomingc@proton.me>
---
MiaoMing Chen (2):
      ipv6: match only unicast routes in addrconf_get_prefix_route()
      selftests: net: check IPv6 prefix route selection in fib_tests.sh

 net/ipv6/addrconf.c                      |  3 ++
 tools/testing/selftests/net/fib_tests.sh | 77 ++++++++++++++++++++++++++++++--
 2 files changed, 77 insertions(+), 3 deletions(-)
---
base-commit: eb71efcafb3c9422025a4c79fcb55afabd859e15
change-id: 20261217-fix-ipv6-prefix-route-type-9f728836a8f4

Best regards,
--  
MiaoMing Chen <miaomingc@proton.me>

