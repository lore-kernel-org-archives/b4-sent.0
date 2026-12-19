From: Liu Changjie <liuchangjie1228@gmail.com>
Date: Sat, 19 Dec 2026 23:51:51 +0800
Subject: [PATCH] riscv: dts: spacemit: k1: fix the GPIO register range
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-fix-k1-gpio-reg-9addt5p1-v1-1-26595e1fa49a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSw7CMAwFr1J5jQXpBxGuUrFwGzc1iLRyAkKqe
 ncSWM7TvNkgsgpHuFYbKL8lyhIymEMF40zBM4rLDPWpPpvaWJzkgw+DfpUFlT1aci51q8FL05C
 11E6u7SDfV+Xs/tL97c/xNdx5TKVXjIEi46AUxrlMi4qXcHxSTKyw719X2kuxnAAAAA==
X-Change-ID: 20261219-fix-k1-gpio-reg-9addt5p1-833a99a4fd45
To: Yixun Lan <dlan@kernel.org>
Cc: Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, spacemit@lists.linux.dev, 
 linux-riscv@lists.infradead.org, devicetree@vger.kernel.org
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797695516; l=2467;
 i=liuchangjie1228@gmail.com; s=20261130; h=from:subject:message-id;
 bh=bkfgSPK44FDH+8t2qYTosyJjyBcdsXPxhnHAXgO7SWc=;
 b=qMxsVGiSKvBYhPKM4j7PoxObddJ1LALY0MRRWQtOnvgojmyBIXFZc05shN4oZjSD6Kdztyx6L
 gjrtimurhpMAPnGm9mdSlR7u9tRuAnwhTQDA7Nwmn/5bzvCfVhlOtf9
X-Developer-Key: i=liuchangjie1228@gmail.com; a=ed25519;
 pk=i6BFrdiJNG0UOwuAiyXtF9ecxYEuqwWBjlQd1+CLrx4=
X-Endpoint-Received: by B4 Relay for liuchangjie1228@gmail.com/20261130 with auth_id=1931
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Section 6.2 of the K1 User Manual lists the K1 GPIO controller as
0x800 bytes at 0xd4019000. The current 0x100-byte reg entry stops just
before bank 3 at 0xd4019100, but the driver writes the bank 3
interrupt mask at 0xd401919c during probe. Because I/O mappings on
RISC-V are page-aligned, this register can still be accessible even
though it falls outside the region reserved by the driver.

Extend the reg size to 0x800 to cover the full GPIO block through
0xd40197ff, stopping before the separate GPIO Edge block at 0xd4019800.

Fixes: 59333128999a ("riscv: dts: spacemit: add gpio support for K1 SoC")
Link: https://github.com/spacemit-com/docs-chip/blob/ac1d1b2c32f9aa82131684c261f76d834a5ca408/en/key_stone/k1/k1_docs/k1_usermanual/6.Address_Mapping.md#L82-L83
Link: https://github.com/spacemit-com/docs-chip/blob/ac1d1b2c32f9aa82131684c261f76d834a5ca408/en/key_stone/k1/k1_docs/k1_usermanual/16.Low-Speed_Interface_System.md#L2576-L2579
Signed-off-by: Liu Changjie <liuchangjie1228@gmail.com>
---
Built the Orange Pi RV2 DTBs with the RISC-V defconfig before and after
this change; the decompiled trees differ only in the GPIO reg size
(0x100 to 0x800). dtbs_check and a separate dt-validate run came back
clean for all 67 DTBs in either build.

Booted both DTBs on an Orange Pi RV2 with the same kernel
(7.4.0-rc4-rv2+) and rootfs. The live GPIO reg size went from
0x100 to 0x800, and /proc/iomem grew from d4019000-d40190ff to
d4019000-d40197ff. spacemit-gpio bound on both boots, though I
didn't toggle GPIO96.

OpenAI Codex helped trace the bank 3 write, apply the proposed
one-line change, verify the result and draft this email.
---
 arch/riscv/boot/dts/spacemit/k1.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/riscv/boot/dts/spacemit/k1.dtsi b/arch/riscv/boot/dts/spacemit/k1.dtsi
index 5d5f7f8a3..60e7266fc 100644
--- a/arch/riscv/boot/dts/spacemit/k1.dtsi
+++ b/arch/riscv/boot/dts/spacemit/k1.dtsi
@@ -621,7 +621,7 @@ i2c6: i2c@d4018800 {
 
 		gpio: gpio@d4019000 {
 			compatible = "spacemit,k1-gpio";
-			reg = <0x0 0xd4019000 0x0 0x100>;
+			reg = <0x0 0xd4019000 0x0 0x800>;
 			clocks = <&syscon_apbc CLK_GPIO>,
 				 <&syscon_apbc CLK_GPIO_BUS>;
 			clock-names = "core", "bus";

---
base-commit: 4dce97c6c265544342e716e62fd24bbb232590c5
change-id: 20261219-fix-k1-gpio-reg-9addt5p1-833a99a4fd45

Best regards,
--  
Liu Changjie <liuchangjie1228@gmail.com>

