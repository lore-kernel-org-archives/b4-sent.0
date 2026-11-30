From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Mon, 30 Nov 2026 20:20:19 +0000
Subject: [PATCH] gpio: sysfs: free the chip attribute group name on
 unexport
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-gpio-sysfs-unexport-leak-v1-1-cbee5951fb00@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTuJrQRSr2JctGXAAdM2HSAYw
 t2tsnyL/3cQykwC92qHTCsLx1CgLhX4lw0DIXfFoK+6UUobHBJHlI/0gkugLcU845vshDU5f3P
 Gtqo1UPKUqeftv348T8viRvLz7wfH8QUA2pwwfAAAAA==
X-Change-ID: 20261129-gpio-sysfs-unexport-leak-4ebc3b9a7179
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>
Cc: linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796070018; l=1239;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=AMMLckPDs4vIkE2bddDeBmcic6F+b2Cd9B8WNU8B8gQ=;
 b=JEP00bDupVp+xDqRABgXN1om6KFLu56eLdj3o1KXJYLtPCVYbRv9GF53OcQ5SVLE/J4o2xaoj
 4ZQ9Hb1ipBRCmuQpU1Cioj1QAkgr+dPOUsCenRRhaMbA2JPVPblqZYN
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gpiod_export() allocates chip_attr_group.name but gpiod_unexport()
never frees it, leaking it on every unexport.

Fixes: 4fa93223e03e ("gpio: sysfs: export the GPIO directory locally in the gpiochip<id> directory")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Found with kmemleak on an Orange Pi 5. 1000 sysfs export/unexport
cycles: 809 leaked names before, 0 after.

Developed with Claude (Anthropic), which wrote the code and the commit
message. I reviewed the change.
---
 drivers/gpio/gpiolib-sysfs.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/gpio/gpiolib-sysfs.c b/drivers/gpio/gpiolib-sysfs.c
index 08f514992569..d0798b3f5383 100644
--- a/drivers/gpio/gpiolib-sysfs.c
+++ b/drivers/gpio/gpiolib-sysfs.c
@@ -958,6 +958,7 @@ static void gpiod_unexport_unlocked(struct gpio_desc *desc)
 
 	sysfs_remove_groups(desc_data->parent,
 			    desc_data->chip_attr_groups);
+	kfree(desc_data->chip_attr_group.name);
 
 	mutex_destroy(&desc_data->mutex);
 	kfree(desc_data);

---
base-commit: 838e2af4fde3f180abdd0e4755be078be7e132a1
change-id: 20261129-gpio-sysfs-unexport-leak-4ebc3b9a7179

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

