From: Slava Birin <slavabirin1@yandex.ru>
Date: Tue, 08 Dec 2026 11:14:40 +0300
Subject: [PATCH] platform/asus: asus-wmi: Restore mic-mute LED state after
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-for-next-v1-1-f1e8df2df195@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVpR2jjKmJBTRmLkhaRiLsrl
 l/yv3dBpMAUoc4uCHRw5MUnqDwDO3V+JMFDMqDESqE0wi1BeDo3oUxZoNYGXSEh5Wsgx+d31bS
 /497PZLd3D/f9ADI0ZoxsAAAA
X-Change-ID: 20261208-for-next-185327782f30
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796717680; l=1855;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=hO9ZCHOUTDWdXSfw2TJEao0feptoAw5Y/tSe+QlYDhU=;
 b=mm4hPbRiu/hrYADFQrxn20PcYDznm/mdC6i4tASYi5bn4lDfNuUc8ZJQ53eDmH4WL/FHhKrb6
 HziCWU/HOe8BPkshpLHBUnSujAPadpZx05eaq3aApNuQ0lhU9FFGblf
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the ASUS Vivobook 15 M1502YA the firmware turns the mic-mute LED off
across hibernation. After resume the microphone is still muted and the
LED class device still reports brightness 1, but the physical LED stays
off until the mute state is toggled again, so it no longer reflects the
actual mute state.

Set LED_CORE_SUSPENDRESUME on the mic-mute LED so the LED core turns it
off on suspend and re-applies the cached brightness through
micmute_led_set() on resume. The Lenovo WMI hotkey utilities driver
does the same for its audio-micmute LED.

Tested on an ASUS Vivobook 15 M1502YA: with the microphone muted, the
LED is lit again after resume from hibernation.

The problem was diagnosed and the change drafted with the help of an AI
coding assistant (Claude); I reviewed and tested the result.

Fixes: b644c95598ad ("platform/x86: asus-wmi: Add mic-mute LED classdev support")
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
platform/asus: asus-wmi: Restore mic-mute LED state after resume
---
 drivers/platform/asus/asus-wmi.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index 552080ff5..c57908e6c 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -2239,6 +2239,7 @@ static int asus_wmi_led_init(struct asus_wmi *asus)
 		asus->micmute_led.max_brightness = 1;
 		asus->micmute_led.brightness_set_blocking = micmute_led_set;
 		asus->micmute_led.default_trigger = "audio-micmute";
+		asus->micmute_led.flags = LED_CORE_SUSPENDRESUME;
 
 		rv = led_classdev_register(&asus->platform_device->dev,
 					   &asus->micmute_led);

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261208-for-next-185327782f30

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

