From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net 0/4] net: mctp: fix bound-socket lookup race and netdev
 register rollback
Date: Sat, 12 Dec 2026 10:32:25 +0100
Message-Id: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM0QqCQBBFf0XucwPOgGv1K9GDrpON0Cq7awTiv
 7vV47ncczYkjaYJ12pD1Lclm0MBPlXwzy6MSjYUhtTiWFgoaKaXzwv5OSrJxZ25bTrH/YDiLFE
 f9vn1bihX3P9jWvtJff6WsO8Ht9InKXYAAAA=
X-Change-ID: 20261212-net-mctp-core-2968175a61bd
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067948; l=2447;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=0Kln+cOFmKtOSiVRSrQVIQj+vE7OBbgZVFziWJ9vhug=;
 b=z2GGYZNJqJE9CBAOvEbeQ/CuZ/tZPFIRYiWNTweop8wInhtk/K+ccLxBMOAvZazVkT+wjWV4V
 VU07ai5YcyZAZ+c7Sa2j66XPQxheknUnsFr6bFgMk9/i3mrTfmg3q1/
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two lifetime bugs in the core AF_MCTP stack and adds
KUnit regression tests for both:

1. mctp_lookup_bind_details() returns a SOCK_RCU_FREE socket under
   rcu_read_lock() without checking or pinning sk_refcnt, allowing
   single-packet delivery onto a dying socket or triggering refcount_t
   addition-on-zero and underflow warnings in mctp_key_alloc() /
   mctp_key_unref(). Pin the matched socket with refcount_inc_not_zero()
   and release it in mctp_dst_input().
2. Add KUnit coverage (mctp_test_bind_lookup_dying_sk) exercising
   single-packet and multi-fragment delivery against zero-refcount bound
   sockets with and without wildcard fallbacks.
3. mctp_register_netdevice() leaks struct mctp_dev (and its netdev
   reference) when register_netdevice() fails before NETDEV_REGISTER
   notifiers run (such as -EEXIST in dev_get_valid_name()). Unwind via
   mctp_unregister(dev).
4. Add KUnit coverage (mctp_test_register_netdev_duplicate_name)
   verifying dev->mctp_ptr and netdev_refcnt_read(dev) on -EEXIST.

Tooling disclosure (Documentation/process/generated-content.rst):
GitHub Copilot (Claude Opus 5.5) was prompted to audit OpenBMC MCTP
socket and netdev teardown paths for concurrency/lifetime bugs, draft
fixes and KUnit regression tests, and perform iterative cold code
reviews; all changes were reviewed and validated by the author.

Validation on net/main:
- Compile-tested (GCC W=1 per-commit bisect and Clang W=1).
- KUnit mctp* suite: all tests passing under ARCH=um (CONFIG_KASAN=y)
  and ARCH=arm (CONFIG_PROVE_LOCKING=y), with revert-falsifiability
  verified for patches 1 and 3 under ARCH=um (CONFIG_KASAN=y).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Felix Marti (4):
      net: mctp: pin bound socket with refcount_inc_not_zero() in lookup
      net: mctp: test: add KUnit test for dying bound socket lookup
      net: mctp: clean up mctp_dev when register_netdevice() fails
      net: mctp: test: add KUnit test for failed mctp_register_netdev() rollback

 net/mctp/device.c          |   7 +-
 net/mctp/route.c           |  12 +++-
 net/mctp/test/route-test.c | 157 +++++++++++++++++++++++++++++++++++++++++++++
 3 files changed, 174 insertions(+), 2 deletions(-)
---
base-commit: 035e8551018552be3eb2fd78c886a0f09d24363e
change-id: 20261212-net-mctp-core-2968175a61bd

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

