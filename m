From: Jeronimo Garcia <garciaj.uk@gmail.com>
Date: Sun, 20 Dec 2026 15:19:53 +0000
Subject: [PATCH] tools/iio: Fix memory leak of trig_dev_name in
 iio_generic_buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-iio-trig-leak-v1-1-9a8f6d7b3a05@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw5AQBBF0a1IjVVCEQNbEQOf1xSCdCMSsXeN4
 Rnce5GDVTjKg4ssDnW6zB5xGFDTV3MH1tabJJIsFolYdeHNascTqpFTiBFTI0nbjHyzWhg9v19
 R/nZ7PaDZ3gnd9wM8D6jScQAAAA==
X-Change-ID: 20261220-iio-trig-leak-4e2f2fbe34d6
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Zhu Jun <zhujun2@cmss.chinamobile.com>
Cc: linux-iio@vger.kernel.org, Jonathan Cameron <jic23@kernel.org>, 
 Jeronimo Garcia <garciaj.uk@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797779992; l=1383;
 i=garciaj.uk@gmail.com; s=20261220; h=from:subject:message-id;
 bh=qdGtxoCeiZ7OMZF/xyhPcEIjypGqFTI3RK0hFpudW8M=;
 b=F/DCy4sr/kA1tXpCKbItuyK52DSGy+hHB0/fBc6GgjOiwKo00AFTkmIGVu82Umm/Zo8/UKNYe
 aTzrmc/1Xh9Ahlqczr1lwujBCHFo2OYXKdKcjBqhINKBgDA8g5E1vk4
X-Developer-Key: i=garciaj.uk@gmail.com; a=ed25519;
 pk=BS3LSKjxjNIWqCpNdAb7AJ5YUhoJ9gmzZqnjKAr31rU=
X-Endpoint-Received: by B4 Relay for garciaj.uk@gmail.com/20261220 with auth_id=1938
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a trigger number is given, main() builds the trigger path with
asprintf() and then allocates trigger_name with malloc(). If that
malloc() fails, the code jumps to the error label without freeing
trig_dev_name, so the string is leaked.

Free trig_dev_name before jumping to the error label.

I checked this by building the tool with AddressSanitizer and running it
against a fake sysfs tree with the second malloc() of
IIO_MAX_NAME_LENGTH forced to fail. Before the change LeakSanitizer
reports a 25 byte leak from the asprintf() call, after the change it
reports nothing.

Fixes: 3c6b818b097d ("tools/iio: Add memory allocation failure check for trigger_name")
Signed-off-by: Jeronimo Garcia <garciaj.uk@gmail.com>
---
 tools/iio/iio_generic_buffer.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/tools/iio/iio_generic_buffer.c b/tools/iio/iio_generic_buffer.c
index 000193612aad..78d0a29e04a1 100644
--- a/tools/iio/iio_generic_buffer.c
+++ b/tools/iio/iio_generic_buffer.c
@@ -553,6 +553,7 @@ int main(int argc, char **argv)
 		}
 		trigger_name = malloc(IIO_MAX_NAME_LENGTH);
 		if (!trigger_name) {
+			free(trig_dev_name);
 			ret = -ENOMEM;
 			goto error;
 		}

---
base-commit: 1e61db4fe7c354e8414e0ea90424301678ab0d41
change-id: 20261220-iio-trig-leak-4e2f2fbe34d6

Best regards,
--  
Jeronimo Garcia <garciaj.uk@gmail.com>

