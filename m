From: Matt Place <matt.d.place@gmail.com>
Date: Sat, 19 Dec 2026 21:37:02 -0500
Subject: [PATCH net] net: dsa: qca: ar9331: write MDIO_CTRL lower half
 first
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-ar9331-mdio-ctrl-v1-1-e0de10fdace7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MWwrCMBAF0K0M97sDTlIkzVbEjz4mOqCpTIoIp
 XsveBZwdjR104ZMO1y/1mytyCQdYX6O9aFsCzIhXMJVggw8+hCj8HuxlefNX5xKTKmX0utU0BE
 +rsV+//KGqhvux3ECX7E6umcAAAA=
X-Change-ID: 20261219-ar9331-mdio-ctrl-8f38841f4ebf
To: Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org
Cc: Oleksij Rempel <o.rempel@pengutronix.de>, 
 Florian Fainelli <f.fainelli@gmail.com>, stable@vger.kernel.org, 
 Matt Place <matt.d.place@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797734270; l=6793;
 i=matt.d.place@gmail.com; s=20261219; h=from:subject:message-id;
 bh=t6iCQbq0xPi+CoN55zk//V2ttqw3UBO5b6+E3wzKxGc=;
 b=cigfQG0eo5nFFNiK5Xk1uCL7PtnevjQZK8Tmn7o897FjlDKSnyv+2FXDmdKADEekmzfidUFZr
 cZ3+4qD7v2zDqwU7n8sZuTrB9n2Vn3lgaPZdIv53FnfCjezx8uQfwjm
X-Developer-Key: i=matt.d.place@gmail.com; a=ed25519;
 pk=bTvDh5s6bkrWEIucLVVoXdrR7cFHVKF9WTnYkD1x5LU=
X-Endpoint-Received: by B4 Relay for matt.d.place@gmail.com/20261219 with auth_id=1935
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit d1a58c013a58 ("net: dsa: qca: ar9331: reorder MDIO write
sequence") made ar9331_mdio_write() write the upper 16 bits of every
32-bit register before the lower 16 bits. That is right for registers
with the trigger bit in the lower half, such as the forwarding database
ones it was written for.

AR9331_SW_REG_MDIO_CTRL is the opposite: its trigger,
AR9331_SW_MDIO_CTRL_BUSY (bit 31), is in the upper half and the PHY
data is in the lower half. Writing the upper half first starts the PHY
access before the lower half is written. When a PHY read completes
before the lower half arrives, that write (zeros, for a read)
overwrites the result. MDIO_CTRL then reads back with BUSY clear, the
address fields intact and the data field 0, and no error is reported.
For BMSR, ar9331_sw_mbus_read() returns 0x10000 (the data mask also
covers the low bit of the register number), genphy_update_link() sees
no link, and phylib logs "Link is Down", then "Link is Up" on the next
poll about one second later.

By inspection, a PHY write has the same window, as the access can
start before its data is written. That has not been observed.

Write the lower half of MDIO_CTRL first, as before d1a58c013a58, and
keep the order of all other registers. ar9331_mdio_write() only sees
the offset in the regmap page window, and offset 0x98 is MDIO_CTRL
only in page 0; in pages 0x100 to 0x102 it is a MIB counter. The
driver only reads those counters, so the page check is defensive, but
it limits the exception to the one register. Track the page last
written for it.

The issue was observed on a device in real use: a Logitech Harmony
Pro 2400 hub (AR9331 SoC, ag71xx, built-in switch PHYs polled by the
Generic PHY driver) running 6.18.65 with out-of-tree board support
(none of it touching ar9331.c) lost the link of its only connected
port for about one second at irregular intervals. The cause was then
found by code inspection with an AI assistant (see below).

It was validated on that device in three ways:

- Unmodified kernel: 3 link drops in 24 minutes.
- With an out-of-tree test PHY driver that counts and repeats BMSR
  reads that have no capability bit set: 46 such reads in 82 minutes,
  logged as 0x10000, and no link drop.
- With a modified ar9331.c in which the write order and a udelay()
  between the two half-writes can be set at runtime. The delay was
  applied to reads of PHYs 1-4 (no link) and not to PHY 0, which has
  the link and makes about 1 in 9 of the BMSR reads. BMSR reads, and
  those with a data field of 0:

    order        delay     reads  empty
    upper first  none       1062      3
    upper first  5 us        531      1
    upper first  20 us       525    466
    upper first  200 us     1053    937
    lower first  none       1584      0
    lower first  200 us     1053      0
    lower first  2000 us     531      0

  From 20 us up, the number of non-empty reads matches the number of
  PHY 0 reads, so every delayed read was empty. A raw MDIO_CTRL value
  of an empty read: 0x48410000.

Testing on the same device: on 6.18.65 with this patch and the
Generic PHY driver, no link drop in 90 minutes. ar9331.c in 6.18.65
differs from mainline in one unrelated line.

On net (7.4.0-rc7, booted from RAM with a minimal initramfs, all
switch drivers built in): this patch alone ran 85 minutes with no link
drop. The delay build, ported to net (four PHYs polled there, delay on
PHYs 1-3, PHY 0 making 1 in 7 of the BMSR reads), behaved the same
way: with the upper half first, 174 of 203 reads were empty at 20 us
and 264 of 308 at 200 us, the rest matching the number of PHY 0 reads;
with the lower half first, no empty read with no delay or with 200 us
or 2000 us. Without a delay no empty read occurred on net in a 2 minute
run (0 of 819), so the failure on an unmodified kernel was only
observed on 6.18.65. No selftests were run.

An AI coding assistant (Claude Code with Claude Opus 5.5) was used for
this work: it found the cause from the symptom and the code, wrote the
change, the test code and the first version of this changelog, and
ran the tests on my device over SSH. I reported the symptom, ruled
out the cabling and network hardware, and reviewed the change, the
results and this text.

Fixes: d1a58c013a58 ("net: dsa: qca: ar9331: reorder MDIO write sequence")
Cc: stable@vger.kernel.org
Signed-off-by: Matt Place <matt.d.place@gmail.com>
---
A revert of d1a58c013a58 would also fix this, since no register the
driver writes today has its trigger in the lower half. This patch
keeps the order that commit introduced for the registers it was meant
for.

The patch builds without new warnings with W=1 (gcc, clang), sparse
and kernel-doc on x86_64, i386 and MIPS.

The delay build and the test PHY driver are test code only:
https://gist.github.com/SlyBlueFox/6f4b7ce8aed91a9ae89cf63baae2857f
With the delay build, "echo 0 > exp_lower_first; echo 200 >
exp_read_delay_us" under /sys/module/ar9331/parameters/ makes every
delayed read (all PHYs but PHY 0) return 0 in the data field.

AR9331_SW_MDIO_CTRL_DATA_M being one bit too wide is not part of the
bug; a cleanup for net-next will follow separately.
---
 drivers/net/dsa/qca/ar9331.c | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/drivers/net/dsa/qca/ar9331.c b/drivers/net/dsa/qca/ar9331.c
index 0222cba5b..ddaef3b77 100644
--- a/drivers/net/dsa/qca/ar9331.c
+++ b/drivers/net/dsa/qca/ar9331.c
@@ -236,6 +236,8 @@ struct ar9331_sw_port {
 };
 
 struct ar9331_sw_priv {
+	/* last value written to AR9331_SW_REG_PAGE, under sbus->mdio_lock */
+	u32 page;
 	struct device *dev;
 	struct dsa_switch ds;
 	struct dsa_switch_ops ops;
@@ -908,6 +910,28 @@ static int ar9331_mdio_write(void *ctx, u32 reg, u32 val)
 		if (ret < 0)
 			goto error;
 
+		priv->page = val;
+		mutex_unlock(&sbus->mdio_lock);
+
+		return 0;
+	}
+
+	/* Unlike the registers described below, MDIO_CTRL (offset 0x98 of
+	 * page 0) has its trigger bit, BUSY, in the upper half. Write its
+	 * lower half first, or the PHY access starts before the lower half is
+	 * written and a read result is overwritten by it.
+	 */
+	if (priv->page == 0 && reg == AR9331_SW_REG_MDIO_CTRL) {
+		ret = __ar9331_mdio_write(sbus, AR9331_SW_MDIO_PHY_MODE_REG,
+					  reg, val);
+		if (ret < 0)
+			goto error;
+
+		ret = __ar9331_mdio_write(sbus, AR9331_SW_MDIO_PHY_MODE_REG,
+					  reg + 2, val >> 16);
+		if (ret < 0)
+			goto error;
+
 		mutex_unlock(&sbus->mdio_lock);
 
 		return 0;

---
base-commit: f9586e5537ad77b981cc3d4647fe3de68c49c69c
change-id: 20261219-ar9331-mdio-ctrl-8f38841f4ebf

Best regards,
-- 
Matt Place <matt.d.place@gmail.com>

