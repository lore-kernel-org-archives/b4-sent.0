From: Yash Dodia <yashdodia.work@gmail.com>
Date: Tue, 29 Dec 2026 15:48:30 +0530
Subject: [PATCH RESEND] staging: fbtft: zero-init init sequence sentinel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-staging-fbtft-init-sentinel-v1-1-eecafa1a58ab@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPaIM2sC/yXMsQoCMQyA4Vc5MhuwFZRz9lYHHcWhvaY1IlGaK
 MJx727V8f+HbwKlyqSw7Sao9GLlu7Rwiw7GS5BCyKk1+KVfO+97VAuFpWCOlg1Z2FBJjIVu6Fx
 OIaxy7DcJmvColPn9009wGI7Dfgfn/9dnvNJoXxrm+QNKTEI2hwAAAA==
X-Change-ID: 20261229-staging-fbtft-init-sentinel-11fdaa3fb97d
To: andy@kernel.org, gregkh@linuxfoundation.org
Cc: linux-fbdev@vger.kernel.org, linux-staging@lists.linux.dev, 
 dri-devel@lists.freedesktop.org, Yash Dodia <yashdodia.work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798539516; l=1800;
 i=yashdodia.work@gmail.com; s=20261229; h=from:subject:message-id;
 bh=jQ2UazSh5o+xxVaUX/vgYJFyvter1cXJN5o9zg7+C/0=;
 b=/6v1WyJGoZLzCFSXj/dpqSHTKwM33cLhhbKIcUVQFz/a39GjpGAmQwlGJeRK7HAovyXTp5pkI
 TgHer9OH2GaAO8VJEcflO+GcBK0DKxs/QIYkkNkrv60iozD6GzDQPfd
X-Developer-Key: i=yashdodia.work@gmail.com; a=ed25519;
 pk=vnRHepKlVkbf85YE5Ezl7sOt3v1G+La7pLheK41pop8=
X-Endpoint-Received: by B4 Relay for yashdodia.work@gmail.com/20261229 with auth_id=2037
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fbtft_init_display_from_property() allocates count + 1 elements so
that the pre-increment reads at the end of the init sequence stay in
bounds. Only count elements are filled from the device property, so
the extra sentinel element is uninitialized when it is read into val
after the last command or delay entry.

Use kzalloc_objs() instead of kmalloc_objs() so the sentinel reads as
zero, which is neither a command nor a delay marker, and the loops
terminate on the index check without consuming uninitialized memory.

Build tested with CONFIG_FB_TFT=m on x86_64 defconfig; no hardware test.

Fixes: 4bcd9eae7310 ("fbtft: Fix the initialization from property algorithm")
Signed-off-by: Yash Dodia <yashdodia.work@gmail.com>
---
Resend with no code change. Previous mail was mangled by Gmail.
Sending via b4 relay as Andy suggested.

To: Andy Shevchenko <andy@kernel.org>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-staging@lists.linux.dev
Cc: linux-fbdev@vger.kernel.org
Cc: dri-devel@lists.freedesktop.org
---
 drivers/staging/fbtft/fbtft-core.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/staging/fbtft/fbtft-core.c b/drivers/staging/fbtft/fbtft-core.c
index c69ba12d4..d0281168f 100644
--- a/drivers/staging/fbtft/fbtft-core.c
+++ b/drivers/staging/fbtft/fbtft-core.c
@@ -849,7 +849,7 @@ static int fbtft_init_display_from_property(struct fbtft_par *par)
 	if (count == 0)
 		return -EINVAL;
 
-	values = kmalloc_objs(*values, count + 1);
+	values = kzalloc_objs(*values, count + 1);
 	if (!values)
 		return -ENOMEM;
 

---
base-commit: 56a798102047d888d67c291556c659daff140593
change-id: 20261229-staging-fbtft-init-sentinel-11fdaa3fb97d

Best regards,
--  
Yash Dodia <yashdodia.work@gmail.com>

