From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net 0/3] net: mctp: i2c: fix active-flow rt_mutex unlock
 and teardown hazards
Date: Sat, 12 Dec 2026 10:33:09 +0100
Message-Id: <20261212-net-mctp-i2c-v1-0-2519d7c1b93d@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM0QqDMBAEf0X2uQfmhBD8ldKHJjntFZpKkoog/
 ntT+zjLzuwoklUKxm5HllWLvlMDc+kQHvc0C2lsDO7ZGjZMSSq9Ql1IOdBgvYvR2ck4j6YsWSb
 dztwV7Ynbfywf/5RQfyEcxxehiZG8dQAAAA==
X-Change-ID: 20261212-net-mctp-i2c-36b8dd86f18b
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, Simon Horman <horms@kernel.org>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067992; l=2064;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=BE8q6nNcD7NGCPiq4X2mwhGqnRtUK69Q7LctEHdnCnw=;
 b=NPafZmLWOBCpP1MCOnWkZypNyIP9Awzh7H3wMgY2eKyihCTgzwU5+0rWFKtJ2Yu+9Z0nrR8On
 W32a6uycYQ6AgxexbTE+GVCsXmdAwCzhkEBQWUsqNC94myjOE7ADOwE
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three teardown bugs in drivers/net/mctp/mctp-i2c.c:

1. Release any flow-held I2C adapter/mux lock from mctp_i2c_tx_thread()
   before exiting rather than from mctp_i2c_midev_free(), preserving
   rt_mutex owner semantics (i2c_lock_bus() / i2c_mux_lock_bus()).
2. Gate enqueueing the embedded midev->unlock_marker skb on
   !midev->tx_stopped under tx_queue.lock (with spin_lock_irqsave() for
   consistency) and unlink unlock_marker before purging queued SKBs on
   teardown.
3. Make mctp_i2c_midev_free() idempotent so mctp_i2c_add_netdev() error
   unwind does not double-unlink midev->list or double-put device
   references when register_netdevice() already invoked ndo_uninit.

Tooling disclosure (Documentation/process/generated-content.rst):
GitHub Copilot (Claude Opus 5.5) was prompted to audit MCTP-over-I2C flow
locking and netdev teardown paths, draft fixes and a loadable QEMU test
module, and perform iterative cold code reviews; all changes were
reviewed and validated by the author.

Validation:
- Compile-tested (GCC W=1 per-commit bisect and Clang W=1) and tested
  against net/mctp KUnit tests (CONFIG_MCTP_TEST=y) on net/main.
- Pre-fix lockdep and refcount_t failures for patches 1-2 reproduced (1
  run) and post-fix verified across 5 rounds on an integration kernel
  under 2-SMP qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y;
  no physical MCTP-over-I2C endpoint hardware attached).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Felix Marti (3):
      net: mctp: i2c: release held bus lock from tx_thread on teardown
      net: mctp: i2c: prevent freeing embedded unlock_marker skb
      net: mctp: i2c: make mctp_i2c_midev_free() idempotent on register error

 drivers/net/mctp/mctp-i2c.c | 72 +++++++++++++++++++++++++++++++++------------
 1 file changed, 53 insertions(+), 19 deletions(-)
---
base-commit: 035e8551018552be3eb2fd78c886a0f09d24363e
change-id: 20261212-net-mctp-i2c-36b8dd86f18b

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

