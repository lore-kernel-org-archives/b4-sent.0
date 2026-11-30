From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:08 +0400
Subject: [PATCH] drm/loongson: Do not add a devres action on every resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d60-v1-1-d88cf22132ab@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDUxjSiuIha0g7FAOoikcXfF8
 kv+9wIIeSaBOgng6WThdYnANAE7dctIil006EwXiLpSojflikyVxlDucKiMI4j15mng63tq2t9
 y9DPZ/Z3DfT/em3G/awAAAA==
X-Change-ID: 20261129-s2p-d60-877e4d1f97de
To: Jianmin Lv <lvjianmin@loongson.cn>, Qianhai Wu <wuqianhai@loongson.cn>, 
 Huacai Chen <chenhuacai@kernel.org>, Mingcong Bai <jeffbai@aosc.io>, 
 Xi Ruoyao <xry111@xry111.site>, Icenowy Zheng <zhengxingda@iscas.ac.cn>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Philipp Stanner <pstanner@redhat.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>
Cc: dri-devel@lists.freedesktop.org, stable@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079376; l=1940;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=N6fdFH5MtviZ1jpKnWWJc/9BP926UOEfDEYhxOUPtXo=;
 b=vkC+kK0Y6gEIid1tnbzc75zYbXVjgcpbpLpfOruIUNBX6EpMvVkKahSr2c7TPg70f5gVX6Jes
 WirxetRszoZCv+P+Ox5isjx6VIJ29I+0D1LvtXUILjQvRojcnhGqvTc
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lsdc_pm_suspend() disables the PCI device with pci_disable_device() and
lsdc_pm_resume() enables it again with pcim_enable_device(). Since
commit f748a07a0b64 ("PCI: Remove legacy pcim_release()") the managed
variant registers a new pcim_disable_device() devres action on each
call, so every suspend and resume cycle leaves one more action on the
device. When the driver is unbound, all of them run: the first one
drops the enable count to zero, the next one triggers the "disabling
already-disabled device" warning, and each further one makes the count
more negative.

The device is already managed from lsdc_pci_probe(). Use the plain
pci_enable_device() in the resume path so that it only balances the
pci_disable_device() done at suspend. lsdc_pm_resume() is also the
.restore callback, and .poweroff does not disable the device, so only
enable it when it is disabled.

Fixes: f748a07a0b64 ("PCI: Remove legacy pcim_release()")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/gpu/drm/loongson/lsdc_drv.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/loongson/lsdc_drv.c b/drivers/gpu/drm/loongson/lsdc_drv.c
index 5a13df31eb90..e5b7b34d739e 100644
--- a/drivers/gpu/drm/loongson/lsdc_drv.c
+++ b/drivers/gpu/drm/loongson/lsdc_drv.c
@@ -428,7 +428,7 @@ static int lsdc_pm_resume(struct device *dev)
 
 	pci_restore_state(pdev);
 
-	if (pcim_enable_device(pdev))
+	if (!pci_is_enabled(pdev) && pci_enable_device(pdev))
 		return -EIO;
 
 	return lsdc_pm_thaw(dev);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d60-877e4d1f97de

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

