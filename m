From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH RFC 0/2] mtd: Keep the owner pinned during device callbacks
 and review unregister
Date: Sat, 12 Dec 2026 09:30:03 +0300
Message-Id: <20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Mj3dySFN3kxJycpMTk7GJd47S01CRLo0TDpOQUJaCegqLUtMwKsHn
 RSkFuzkqxEMHi0qSs1OQSkElKtbUAc2bdWnYAAAA=
X-Change-ID: 20261212-mtd-callbacks-3ffeb92a1bcd
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>
Cc: James Hilliard <james.hilliard1@gmail.com>, 
 linux-mtd@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797057003; l=2284;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=NyZDMUzdAW17vP4rbDOr4SSCMnfMI4zYwiQfqsimazY=;
 b=b/hfOS7nMssmjR2Ay/I2TCot3KvlTOf40DiXiEKI3GxbZWEVT9phQTQ1HBNF74GJr4UtpwwWd
 vjaUYHiXf9eAVh/9PokuI60TlZksEik12ibw1saFuBBWyvdDyoIsmpj
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This RFC grew out of the CS7542 NAND review [1] and the discussion
about retaining an MTD object across unbind [2]. The controller has
managed hardware resources. An open partition can keep a separate
reference to the chip state until the last close.

Patch 1 moves the existing module reference around both driver
callbacks. This lets a driver drop its last private reference in
_put_device() without having to manage a second module reference in
the callback. The driver still has to stop I/O before its registers
and clocks go away. Is this the right contract for these hooks?

Patch 2 is a separate question about error handling. When removing a
partition returns -ENODEV, the partition walk continues, but the
caller skips removal of the registered master. Should we finish that
step and preserve the partition error, or treat a missing partition
as an invariant violation? I have no reproducer for a missing entry
in normal use. This path was tested with an injected return value.

Neither patch changes virtual concatenation or converts drivers away
from managed resources.

Testing on v7.4-rc6 included ARM builds and a host harness compiled
with GCC and Clang. It exercised the three MTD core functions with
stubbed module, reference and unregister operations, including failed
gets and the two partitioned-master settings. On a Securifi Almond+
the combined RAM kernel with the local CS7542 driver removed and
restored 16 read-only partitions. Samples from two partitions matched
after rebind. All files were closed before unbind on the board.

OpenAI Codex helped review the lifetime rules, draft the changes and
this message, and run the build, harness and board checks.

[1] https://lore.kernel.org/all/sashiko-outbox-258556@kernel.org/
[2] https://lore.kernel.org/all/878q26k5g0.fsf@bootlin.com/

---
Fil Dunsky (2):
      mtd: Hold the owner across the device callbacks
      mtd: Finish removing the master if a partition was already absent

 drivers/mtd/mtdcore.c | 35 ++++++++++++++++++++---------------
 1 file changed, 20 insertions(+), 15 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261212-mtd-callbacks-3ffeb92a1bcd

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

