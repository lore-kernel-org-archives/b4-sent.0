From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH 0/2] i2c: aspeed: fix transfer timeout stack UAF and remove
 ordering
Date: Sat, 12 Dec 2026 10:33:17 +0100
Message-Id: <20261212-i2c-aspeed-v1-0-eb797754ee51@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMMQqDQBBG4avI1FlwBhX0KiGF7v7qWBjZSUQQ7
 +6q5Ve8t5MhKoyabKeIVU2/cwK/MvJjOw9wGpJJcqlYWJyKd60tQHABZc19UUlZMKVgieh1u2f
 vz2P7dxP87zrQcZxrYdZSbgAAAA==
X-Change-ID: 20261212-i2c-aspeed-de591f462541
To: Ryan Chen <ryan_chen@aspeedtech.com>, 
 Benjamin Herrenschmidt <benh@kernel.crashing.org>, 
 Joel Stanley <joel@jms.id.au>, Andi Shyti <andi.shyti@kernel.org>, 
 Andrew Jeffery <andrew@codeconstruct.com.au>, 
 Billy Tsai <billy_tsai@aspeedtech.com>
Cc: Brendan Higgins <brendan.higgins@linux.dev>, 
 Tommy Huang <tommy_huang@aspeedtech.com>, linux-i2c@vger.kernel.org, 
 openbmc@lists.ozlabs.org, linux-arm-kernel@lists.infradead.org, 
 linux-aspeed@lists.ozlabs.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797068000; l=1894;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=5ObxqpwmWhgvmXzftcfsjpaLtQdHpU9i7GFWr3c9G/I=;
 b=wQtUFdDYc7HxFPo256mEdjlnPdfquLgPwBB7oHNN0K1nD/lDzN5I2vFHfE3PHtLQry2cCpmVh
 t2WPfjxep59CYAKHcA/m1FH4bS6EBnsA0MUVLbt7WkP2FSqTsH7dsMR
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two bugs in drivers/i2c/busses/i2c-aspeed.c
(targeting i2c/i2c-fixes):

1. Clear bus->msgs, bus->msgs_index, bus->msgs_count, bus->master_state,
   and armed master command bits under bus->lock when
   wait_for_completion_timeout() expires so a racing IRQ on another CPU
   cannot dereference stack-allocated i2c_msg buffers after
   aspeed_i2c_master_xfer() returns -ETIMEDOUT, and allow
   ASPEED_I2C_MASTER_STOP to complete when bus->msgs is NULL.
2. Unregister the I2C adapter before disabling hardware, ack latched
   interrupts, synchronize/free the IRQ before asserting reset, check
   probe reset/IRQ errors, and quiesce controller registers on probe
   failure paths sharing bus->rst.

Tooling disclosure (Documentation/process/generated-content.rst):
GitHub Copilot (Claude Opus 5.5) was prompted to audit Aspeed I2C
timeout and controller unbind paths, draft fixes, and perform iterative
cold code reviews; all changes were reviewed and validated by the
author.

Validation:
- Compile-tested (GCC W=1 per-commit bisect and Clang W=1) on
  i2c/i2c-fixes.
- Regression-tested across NACK transfers, disable_irq()-induced
  timeouts, and repeated sysfs unbind/bind cycles on 1e78a080.i2c under
  2-SMP qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no
  physical AST2400/AST2500/AST2600 silicon attached).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Felix Marti (2):
      i2c: aspeed: clear bus->msgs under lock on transfer timeout
      i2c: aspeed: unregister adapter and free IRQ before asserting reset

 drivers/i2c/busses/i2c-aspeed.c | 120 ++++++++++++++++++++++++++++++----------
 1 file changed, 92 insertions(+), 28 deletions(-)
---
base-commit: 05095bfe7562ed171e2b1154139dd70f3f63117f
change-id: 20261212-i2c-aspeed-de591f462541

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

