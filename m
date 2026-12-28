From: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
Date: Tue, 29 Dec 2026 01:58:36 +1100
Subject: [PATCH] Input: adc-joystick - invert using axis code, not channel
 index
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-adc-joystick-invert-v1-1-4c5d87556c34@tom-fitzhenry.me.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDuQBBT1KtKFTsZ2FGLJRGkR7
 26sy7f4fwflKKzQFjtE3kRlCRn2UQC9+/BiFJ8NzrjKOldj7wmn5adJaEYJG8eE1jOZemjKpjK
 Qy0/kUb7/a/e8reswMaVrBcdxAslEwTR3AAAA
X-Change-ID: 20261228-adc-joystick-invert-1dec08b95960
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Artur Rojek <contact@artur-rojek.eu>, 
 Chris Morgan <macromorgan@hotmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openssh-sha256; t=1798470190; l=1757;
 i=tom@tom-fitzhenry.me.uk; h=from:subject:message-id;
 bh=YLn+gUED5rToNKEogJ9Nb9a6fzG1RKjVkeWek7tp2sQ=;
 b=U1NIU0lHAAAAAQAAAEoAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAAAgDXehCuTKA
 LHgb0dV4iN0i0u2llSZLYgKMx+YPQY94aMAAAAEc3NoOgAAAAZwYXRhdHQAAAAAAAAABnNoYTUx
 MgAAAGcAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAABAcleZ40gaX+80DWrV0W5qPYK
 +w+qXIGWot2+bXkRmStqM+XhBKNl8upyYkLLrERdGNysLpfQxcZnksn9xpt/tDgEAAPMF
X-Developer-Key: i=tom@tom-fitzhenry.me.uk; a=openssh;
 fpr=SHA256:iW7ZhkItpYkdkVqq2vhEns5lEAcinyFe0f7Wyyt9NdA
X-Endpoint-Received: by B4 Relay for tom@tom-fitzhenry.me.uk/default with auth_id=2025
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adc_joystick_poll() and adc_joystick_handle() pass the channel index i
to adc_joystick_invert(), which looks up min/max via
input_abs_get_min() and input_abs_get_max(). Those are indexed by the
evdev axis code, not the channel number.

Pass joy->axes[i].code instead, matching input_report_abs().

Fixes: 6560cfcfb465 ("Input: adc-joystick - handle inverted axes")
Cc: stable@vger.kernel.org
Signed-off-by: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
---
Diagnosed and drafted with an LLM while bringing up Linux on an Anbernic
RG40XX-H; reviewed and tested on that hardware.
---
 drivers/input/joystick/adc-joystick.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/input/joystick/adc-joystick.c b/drivers/input/joystick/adc-joystick.c
index 71aa1f07bc44..2bf56ed6e35e 100644
--- a/drivers/input/joystick/adc-joystick.c
+++ b/drivers/input/joystick/adc-joystick.c
@@ -45,7 +45,7 @@ static void adc_joystick_poll(struct input_dev *input)
 		if (ret < 0)
 			return;
 		if (joy->axes[i].inverted)
-			val = adc_joystick_invert(input, i, val);
+			val = adc_joystick_invert(input, joy->axes[i].code, val);
 		input_report_abs(input, joy->axes[i].code, val);
 	}
 	input_sync(input);
@@ -95,7 +95,7 @@ static int adc_joystick_handle(const void *data, void *private)
 		else
 			val &= GENMASK(msb, 0);
 		if (joy->axes[i].inverted)
-			val = adc_joystick_invert(joy->input, i, val);
+			val = adc_joystick_invert(joy->input, joy->axes[i].code, val);
 		input_report_abs(joy->input, joy->axes[i].code, val);
 	}
 

---
base-commit: 046d10ff7e3fb7ba190c4bd99e6af7b6c202b2b3
change-id: 20261228-adc-joystick-invert-1dec08b95960

Best regards,
--  
Tom Fitzhenry <tom@tom-fitzhenry.me.uk>

