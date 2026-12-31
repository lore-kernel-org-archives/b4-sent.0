From: Chanwoo Park <pcw1658@gmail.com>
Date: Fri, 01 Jan 2027 00:22:30 +0900
Subject: [PATCH] mei: me: skip mei_csc_pg_blocked() on non-GSCFI and D0i3
 devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-mei-csc-pg-blocked-v1-1-4d5ee6102d65@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw6CQAxG4VchXdtkigGjr2JcDOUH6gXIVI0J4
 d0dZfktzlnIkQxOp2KhhLe5TWOG7ArSIY492NpsKkN5CBKEHzBWV557bu6T3tByXYlUMSLiuKc
 czgmdff7T82Wzv5or9Pk70bp+AYCsBWV2AAAA
X-Change-ID: 20270101-mei-csc-pg-blocked-65115aaeae93
To: Alexander Usyskin <alexander.usyskin@intel.com>, 
 Arnd Bergmann <arnd@arndb.de>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, Chanwoo Park <pcw1658@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798730549; l=1350;
 i=pcw1658@gmail.com; s=20261231; h=from:subject:message-id;
 bh=eQv9//Fl4gEntZnnsnWX+1ygUFeiSmnmJORD2Xj0488=;
 b=u/fEhHKS3ZWIMyz72Ik4X1UkWsdnxDK+VRwUhb+zqKSa9zFFqpp6mhgt9toOlJWFH639yeiWI
 T6z4/XVi1mrBQSXI251U8TpcqSoQQ02YhxEMSJFHztNwCyQpA12cw44
X-Developer-Key: i=pcw1658@gmail.com; a=ed25519;
 pk=nhPk1g8Olo1Anc9sKGQp99ThZKX06Z4+sUzzZslmvmU=
X-Endpoint-Received: by B4 Relay for pcw1658@gmail.com/20261231 with auth_id=2066
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

While mei_me_hw_start() already avoids calling mei_csc_pg_blocked() when
hw->d0i3_supported is set, mei_me_irq_thread_handler() calls it
unconditionally on every interrupt.

PCI_CFG_HFS_2_D3_BLOCK is specific to discrete-GPU CSC/GSCFI firmware; on
integrated PCH CSME devices (which are not GSCFI and use D0i3), reading
PCI_CFG_HFS_2 on every IRQ is an unnecessary PCI config-space read and
could misinterpret unrelated HFS_2 bits.

Guard mei_csc_pg_blocked() so it returns false when !kind_is_gscfi(dev) or
hw->d0i3_supported is true.

Signed-off-by: Chanwoo Park <pcw1658@gmail.com>
---
 drivers/misc/mei/hw-me.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/misc/mei/hw-me.c b/drivers/misc/mei/hw-me.c
index 8ecd99e63..940a8fb01 100644
--- a/drivers/misc/mei/hw-me.c
+++ b/drivers/misc/mei/hw-me.c
@@ -230,6 +230,9 @@ static bool mei_csc_pg_blocked(struct mei_device *dev)
 	struct mei_me_hw *hw = to_me_hw(dev);
 	u32 reg = 0;
 
+	if (!kind_is_gscfi(dev) || hw->d0i3_supported)
+		return false;
+
 	hw->read_fws(dev, PCI_CFG_HFS_2, "PCI_CFG_HFS_2", &reg);
 	return (reg & PCI_CFG_HFS_2_D3_BLOCK) == PCI_CFG_HFS_2_D3_BLOCK;
 }

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-mei-csc-pg-blocked-65115aaeae93

Best regards,
--  
Chanwoo Park <pcw1658@gmail.com>

