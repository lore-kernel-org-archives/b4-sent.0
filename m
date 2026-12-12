From: Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
Date: Sat, 12 Dec 2026 19:36:37 +0000
Subject: [PATCH v2] of: address: Use pr_debug() for bad cell counts in
 address translation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-of-address-size-cells-0-v2-1-2aea4f96976a@etk-conseil.fr>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4V07Zi28pKV/2FY0HYqo4SaDhKV8
 O8CunV5knvPmQRjJGRRJZOIOBJT6BfQu0TYtukvCOQWFlrqXGl5hOChcS4iMzC9ESx2HYMEowt
 VutShdwexvO8RPT0387n+Mj/MFe2w6tZFSzyE+NrSo1p3v4qSfyujAgW6zE2ms8KZVJ5wuIENP
 SN1ex9FPc/zB2HZYz7VAAAA
X-Change-ID: 20261209-of-address-size-cells-0-b2718d4defd3
To: Rob Herring <robh@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797104196; l=4326;
 i=etienne.tomiak@etk-conseil.fr; s=20261209; h=from:subject:message-id;
 bh=ojCkfXHpFAnXJHKm5PirV7OeyqzMXlg7f2oWUnmz4m4=;
 b=s57LCpVlhj3ESj+kDmEI0vCHEvSVL1MRMjMXGPm1Vf/EGCAshw+L18EuHPuMWWT003QSKxmtO
 T8tLzdJYlefC2zt8M1wsYUDE0NoiV3dOGuhPK+vDij+I/qTDq3arNZ+
X-Developer-Key: i=etienne.tomiak@etk-conseil.fr; a=ed25519;
 pk=vYV2VVS7RQ0y0K/HmcwUJEhXKIHmz0OzsB1AAMifFmk=
X-Endpoint-Received: by B4 Relay for etienne.tomiak@etk-conseil.fr/20261209 with auth_id=1812
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Devices created by of_platform_populate() below a node that sits on a
bus with #size-cells = <0> have "reg" values local to that node: the
functions of an MFD on I2C, SPI or SPMI that describe register windows,
or MTD partitions below a NAND chip select. of_device_alloc() (through
of_address_count()) and of_device_make_bus_id() still try to translate
them to CPU addresses. The translation fails as expected, but the walk
up the tree reaches the #size-cells = <0> level and logs an error. For
example, on the ASUS GT-AC5300 (bcm4908-asus-gt-ac5300.dts):

  OF: Bad cell count for /bus@ff800000/nand-controller@1800/nand@0/partitions

This is printed twice for each device created from a
"brcm,bcm4908-firmware" partition, and once more when the NVMEM layout
device of partition@0 is named with of_device_make_bus_id(). Out of
tree, the Apple iPad mini 2 prints it nine times at boot for the
children of its Dialog D2089 PMIC, an I2C device.

The DT is valid. As the comment above __of_translate_address() says,
crossing a level with #size-cells = 0 means that the address cannot be
translated. When the node itself sits on such a bus, this is already
logged at debug level since commit d9c6866be8a1 ("of: kill off
of_can_translate_address"). Only the check in the upward walk still
uses pr_err().

Use pr_debug() there too. A bus with a non-zero #size-cells can also
be non-translatable, so do not single out #size-cells = <0>. The
translation still returns OF_BAD_ADDR, so device names and resources
do not change.

Link: https://lore.kernel.org/all/f4d9a3e1-bb7f-353f-44e1-501fd7985b37@gmail.com/
Suggested-by: Rob Herring <robh@kernel.org>
Signed-off-by: Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
---
Testing, on top of robh/for-next:
- A local OF unittest case (not part of this patch) populates two
  children of a node on a #size-cells = <0> bus, on QEMU arm64 virt.
  Without this patch the boot log has 4 "OF: Bad cell count" errors,
  with v2 none. The device names and resource counts are the same, and
  the unittest results are the same (438 passed, 0 failed).
- drivers/of/ builds with W=1 for arm64 and x86_64 without new warnings.
- The BCM4908 numbers above come from the code and the compiled DTB.
  They are not tested on hardware.

v1 was also tested on an Apple iPad mini 2, with the OrchardLinux
kernel (7.3-rc1 based, out of tree), booted from RAM. v2 takes the same
path for these nodes; it was not run again on that device:
- The 9 "OF: Bad cell count for .../pmic@3c" errors are gone, and
  the boot log has no other message at error level or above.
- The same 11 platform devices are created below the PMIC, with the
  same names and drivers. Lockdep reports nothing.
- With dyndbg="file drivers/of/address.c +p", the 9 messages are
  back at debug level, while translating the 4 child nodes.

The analysis, this patch and its changelog were prepared with the help
of AI coding assistants: OpenAI Codex (gpt-6.2) for the first analysis,
and Claude Code (claude-opus-5-5) for this patch, the test case and the
changelog.
---
Changes in v2:
- Use pr_debug() for every bad cell count in the upward walk, not only
  for #size-cells = <0> (Rob Herring).
- Reword the commit message accordingly.
- Link to v1: https://patch.msgid.link/20261210-of-address-size-cells-0-v1-1-286b5257db40@etk-conseil.fr

To: Rob Herring <robh@kernel.org>
To: Saravana Kannan <saravanak@kernel.org>
To: Marek Szyprowski <m.szyprowski@samsung.com>
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
---
 drivers/of/address.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/of/address.c b/drivers/of/address.c
index 499d37cea..f6aceaea4 100644
--- a/drivers/of/address.c
+++ b/drivers/of/address.c
@@ -560,7 +560,7 @@ static u64 __of_translate_address(struct device_node *node,
 			return OF_BAD_ADDR;
 		pbus->count_cells(dev, &pna, &pns);
 		if (!OF_CHECK_COUNTS(pna, pns)) {
-			pr_err("Bad cell count for %pOF\n", dev);
+			pr_debug("Bad cell count for %pOF\n", dev);
 			return OF_BAD_ADDR;
 		}
 

---
base-commit: 630003ff92cf170953cbdfa40408eb9b5f24363c
change-id: 20261209-of-address-size-cells-0-b2718d4defd3

Best regards,
--  
Etienne Tomiak <etienne.tomiak@etk-conseil.fr>

