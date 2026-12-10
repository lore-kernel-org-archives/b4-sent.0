From: Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
Date: Thu, 10 Dec 2026 17:31:52 +0000
Subject: [PATCH] of: address: Quiet the error when crossing a #size-cells =
 <0> bus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-of-address-size-cells-0-v1-1-286b5257db40@etk-conseil.fr>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTtJW42oVzEuoPMXxhAwHTRGw
 t2tsvwW7y1kyAqjS7VQxktNp7HA7yqKfTN2YJViCi4cfXBnnhI3IhlmbPoBRwyDseM21P4kB0G
 SPZX6kZH0/T9fb5vt2d4R59+O1vULGrUKhHsAAAA=
X-Change-ID: 20261209-of-address-size-cells-0-b2718d4defd3
To: Rob Herring <robh@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796923911; l=4809;
 i=etienne.tomiak@etk-conseil.fr; s=20261209; h=from:subject:message-id;
 bh=BlnMzw18P7zaa1ndk0a7aJoUKmiL78XDFH7KNXUCBa8=;
 b=Iuy+ftHKhsWhXgNJAfV/8WdAHrZfzTHnKetCkZL/Nv22oOFeqUU+GNLQp55Fb64CVKgADngyZ
 r8o4Rbf2gpyBfgnHIiX3AFRE2joxGH9fyh9XK9OxVEqz+MmF+UC6LOn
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

Use pr_debug() there too when the parent bus has a valid #address-cells
and #size-cells = <0>. The translation still returns OF_BAD_ADDR, so
device names and resources do not change. Other invalid cell counts are
still reported as errors.

Link: https://lore.kernel.org/all/f4d9a3e1-bb7f-353f-44e1-501fd7985b37@gmail.com/
Signed-off-by: Etienne Tomiak <etienne.tomiak@etk-conseil.fr>
---
The OrchardLinux maintainer suggested asking here first whether this
should be quieted in address.c, or whether the creation of MFD child
devices should skip the translation instead:
https://github.com/OrchardLinux/orchard/issues/713

This patch does the former. It extends what d9c6866be8a1 did for a node
sitting directly on a #size-cells = <0> bus, and one change covers all
callers: of_device_alloc(), of_device_make_bus_id() and the NVMEM layout
devices. Skipping the translation would need a helper similar to the
of_can_translate_address() removed by d9c6866be8a1, called from
of_device_alloc() and of_device_make_bus_id(). I can send that version
instead if you prefer it.

Testing, on top of robh/for-next:
- A local OF unittest case (not part of this patch) populates two
  children of a node on a #size-cells = <0> bus, on QEMU arm64 virt.
  Without this patch the boot log has 4 "OF: Bad cell count" errors,
  with it none. The device names and resource counts are the same, and
  the unittest results are the same.
- drivers/of/ builds with W=1 for arm64 and x86_64 without new warnings.
- The BCM4908 numbers above come from the code and the compiled DTB.
  They are not tested on hardware.

Tested on an Apple iPad mini 2, with the OrchardLinux kernel (7.3-rc1
based, out of tree) plus this patch, booted from RAM:
- The 9 "OF: Bad cell count for .../pmic@3c" errors are gone, and
  the boot log has no other message at error level or above.
- The same 11 platform devices are created below the PMIC, with the
  same names and drivers. Lockdep reports nothing.
- With dyndbg="file drivers/of/address.c +p", the 9 messages are
  back at debug level, while translating the 4 child nodes. The
  other debug messages with the same text come from the existing
  pr_debug() for the PMIC node itself, which this patch does not
  touch.

The analysis, this patch and its changelog were prepared with the help
of AI coding assistants: OpenAI Codex (gpt-6.2) for the first analysis,
and Claude Code (claude-opus-5-5) for this patch, the test case and the
changelog.
---
 drivers/of/address.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/of/address.c b/drivers/of/address.c
index 499d37cea..4f3c1ce67 100644
--- a/drivers/of/address.c
+++ b/drivers/of/address.c
@@ -560,7 +560,14 @@ static u64 __of_translate_address(struct device_node *node,
 			return OF_BAD_ADDR;
 		pbus->count_cells(dev, &pna, &pns);
 		if (!OF_CHECK_COUNTS(pna, pns)) {
-			pr_err("Bad cell count for %pOF\n", dev);
+			/*
+			 * #size-cells = <0> (I2C, SPI, ...) is valid, it just
+			 * means that the address is not translatable.
+			 */
+			if (OF_CHECK_ADDR_COUNT(pna) && !pns)
+				pr_debug("Bad cell count for %pOF\n", dev);
+			else
+				pr_err("Bad cell count for %pOF\n", dev);
 			return OF_BAD_ADDR;
 		}
 

---
base-commit: 630003ff92cf170953cbdfa40408eb9b5f24363c
change-id: 20261209-of-address-size-cells-0-b2718d4defd3

Best regards,
--  
Etienne Tomiak <etienne.tomiak@etk-conseil.fr>

