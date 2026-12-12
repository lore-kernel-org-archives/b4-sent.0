From: Kaan ILGIN <kaanbusiness03@protonmail.com>
Date: Sat, 12 Dec 2026 19:15:30 +0300
Subject: [PATCH] ARM: xen: update devicetree binding reference to xen.yaml
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fix-arm-xen-doc-ref-v1-1-9fc44ca5c012@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MywqAIBAAfyX23IJu0utXooPZVnvIQiEE6d+Tj
 jMwkyFyEI4wVhkCPxLl8gV0XYE7rN8ZZS0MpKjVpAk3SWjDiYk9rpfDwBs2hrgfnFHdoqGUd5G
 S/us0v+8H67M7GWUAAAA=
X-Change-ID: 20261212-fix-arm-xen-doc-ref-342e89c407b1
To: Stefano Stabellini <sstabellini@kernel.org>, 
 Russell King <linux@armlinux.org.uk>, "Rob Herring (Arm)" <robh@kernel.org>, 
 Tejas Mutalikdesai <tejasmutalikdesai@gmail.com>
Cc: xen-devel@lists.xenproject.org, linux-arm-kernel@lists.infradead.org, 
 Kaan ILGIN <kaanbusiness03@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797092137; l=1220;
 i=kaanbusiness03@protonmail.com; s=20261212; h=from:subject:message-id;
 bh=AZGly1YlBTLWPZzLhtOjHsk0+y9dK8GYNrC3Ft5u/ec=;
 b=7wXelexbsPbEYh0rxU537YEFzL5f7J7CSVFqxByYGRwHR2XZkvwSLuKwwcjZoDoA0PO5kA9xI
 snRx4h3YByvCqP2JanNQe+dlcitJuWsEKH1s/cDl5BjCz8CpPmx2SFn
X-Developer-Key: i=kaanbusiness03@protonmail.com; a=ed25519;
 pk=NHMGNZtXSnIQvzAIImDOo6XPrVDzVfPJzAEqTXSSEt8=
X-Endpoint-Received: by B4 Relay for kaanbusiness03@protonmail.com/20261212 with auth_id=1856
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 4dbfe5467485 ("dt-bindings: arm: xen: Convert to DT schema")
converted Documentation/devicetree/bindings/arm/xen.txt to xen.yaml,
leaving a stale comment reference in arch/arm/xen/enlighten.c.

Update the comment to point to xen.yaml, fixing the warning reported
by tools/docs/documentation-file-ref-check.

Fixes: 4dbfe5467485 ("dt-bindings: arm: xen: Convert to DT schema")
Signed-off-by: Kaan ILGIN <kaanbusiness03@protonmail.com>
---
 arch/arm/xen/enlighten.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm/xen/enlighten.c b/arch/arm/xen/enlighten.c
index 25a0ce3b4584..0b7b7e3417e3 100644
--- a/arch/arm/xen/enlighten.c
+++ b/arch/arm/xen/enlighten.c
@@ -251,7 +251,7 @@ static int __init fdt_find_hyper_node(unsigned long node, const char *uname,
 }
 
 /*
- * see Documentation/devicetree/bindings/arm/xen.txt for the
+ * see Documentation/devicetree/bindings/arm/xen.yaml for the
  * documentation of the Xen Device Tree format.
  */
 void __init xen_early_init(void)

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261212-fix-arm-xen-doc-ref-342e89c407b1

Best regards,
-- 
Kaan ILGIN <kaanbusiness03@protonmail.com>

