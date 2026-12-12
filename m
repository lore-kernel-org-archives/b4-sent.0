From: Andrei Aleksandrov <aladex@gmail.com>
Date: Sat, 12 Dec 2026 11:12:12 +0100
Subject: [PATCH v6 3/3] ALSA: usb-audio: Handle the EPOS GSX 1000 v2 volume
 ring in the driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-gsx1000-v6-3-70a833d73e24@gmail.com>
References: <20261212-gsx1000-v6-0-70a833d73e24@gmail.com>
In-Reply-To: <20261212-gsx1000-v6-0-70a833d73e24@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 linux-input@vger.kernel.org, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Andrei Aleksandrov <aladex@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797070329; l=8848;
 i=aladex@gmail.com; s=20261127; h=from:subject:message-id;
 bh=tyam/m6lCL4NhZOZEmqwuTShx6QRUJtntoB61eEXPig=;
 b=UXclZuBA7KEX9u2NutG53lVAik+aXfIS5A0x9z/8f0N6zhLNQaizt507Ecin56OGXZ2Amv4jW
 uPyakhNz2+4APRgSo3gS7ssOPF39EtL6+LaDM/F/tB+Cq/A1N84aMlK
X-Developer-Key: i=aladex@gmail.com; a=ed25519;
 pk=BRFQEVGQ1X027TItMW+SIsAtbYscopzlk1EJT8Girkg=
X-Endpoint-Received: by B4 Relay for aladex@gmail.com/20261127 with auth_id=1663
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The volume ring of the GSX 1000 v2 is an encoder that does not report
its direction. The device sends HID Vol+/Vol- (consumer usages 0xe9 and
0xea, report 2 on interface 5) until the volume the host writes to FU 12
matches the ring position, one event per detent. Windows answers every
event with a 2 % step on its volume scale; the device compares the
written value with 1/256 dB precision and stops asking once it matches.

On Linux these events reach the desktop as global KEY_VOLUMEUP and
KEY_VOLUMEDOWN, the desktop applies its own step size (5 % by default in
KDE), the result does not match the ring, and the device keeps
correcting: the volume oscillates or runs away. Existing workarounds
remap the keys to "reserved" in hwdb, which disables the ring.

Register an input handler that filters KEY_VOLUMEUP/KEY_VOLUMEDOWN only
from input devices whose parent is this USB device, so another keyboard
or another GSX is not affected. Each press steps the control added in the
previous patch by 2, as Windows does, and notifies user space; the
device then sees the expected value, and the ring and the display stay
in sync. The step runs in a work item because the filter is called in
atomic context and the USB write sleeps. The work runs on the freezable
workqueue, so it does not race with system suspend and resume, and keeps
the device awake with a runtime PM reference on the control interface
rather than through chip->active, which probe and resume raise without
taking one. On disconnect the handler is unregistered right away, even
if user space keeps the card open.

Tested with a GSX 1000 v2 (firmware 2.13) on PipeWire/KDE: slow and fast
turns in both directions, 0 -> 100 % by the ring, slider changes,
unplug/replug and suspend/resume (the desktop volume is restored on the
device).
usbmon shows one SET_CUR pair per detent and no reversals, as in the
Windows captures.

Link: https://github.com/Aladex/epos-gsx
Signed-off-by: Andrei Aleksandrov <aladex@gmail.com>
---
 sound/usb/mixer_quirks.c | 153 +++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 153 insertions(+)

diff --git a/sound/usb/mixer_quirks.c b/sound/usb/mixer_quirks.c
index 538e4e2267d5..ac608e3f6aaa 100644
--- a/sound/usb/mixer_quirks.c
+++ b/sound/usb/mixer_quirks.c
@@ -4705,11 +4705,18 @@ static const DECLARE_TLV_DB_RANGE(snd_gsx1000_vol_tlv,
 	74, 100, TLV_DB_SCALE_ITEM(-442, 17, 0),
 );
 
+#define SND_GSX1000_RING_STEP	2	/* one ring detent, as on Windows */
+
 struct snd_gsx1000_vol {
 	struct usb_mixer_elem_list list;	/* kctl private data */
 	struct mutex lock;			/* serializes value and USB writes */
 	unsigned int value;			/* 0..SND_GSX1000_VOL_STEPS */
 	bool synced;				/* the device holds value */
+	struct work_struct ring_work;
+	atomic_t ring_delta;
+	struct input_handler ih;
+	struct input_device_id id_table[2];
+	bool ih_registered;
 };
 
 #define to_gsx1000_vol(l)	container_of(l, struct snd_gsx1000_vol, list)
@@ -4829,10 +4836,150 @@ static const struct snd_kcontrol_new snd_gsx1000_vol_control = {
 	.tlv = { .p = snd_gsx1000_vol_tlv },
 };
 
+/*
+ * The ring keeps sending Vol+/Vol- until the host volume matches the ring
+ * position, one detent per event.  Answer these requests here instead of
+ * passing them on as global volume keys, so the desktop does not apply its
+ * own step size to them and only this card is affected.
+ */
+static void snd_gsx1000_ring_work(struct work_struct *work)
+{
+	struct snd_gsx1000_vol *vol =
+		container_of(work, struct snd_gsx1000_vol, ring_work);
+	struct snd_usb_audio *chip = vol->list.mixer->chip;
+	int delta = atomic_xchg(&vol->ring_delta, 0);
+	struct usb_interface *intf;
+	int value, changed, err;
+
+	if (!delta || atomic_read(&chip->shutdown))
+		return;
+
+	/*
+	 * Keep the device awake through its own control interface instead of
+	 * snd_usb_lock: this work is not synchronized with probe and resume,
+	 * which raise chip->active without taking runtime PM references, so
+	 * snd_usb_autoresume() could pair with a put it never got.  Removal
+	 * cancels the work before the mixer goes away.
+	 */
+	intf = usb_ifnum_to_if(chip->dev, SND_GSX1000_CTRL_IFNUM);
+	if (!intf)
+		return;
+	err = usb_autopm_get_interface(intf);
+	if (err < 0)
+		return;
+
+	scoped_guard(mutex, &vol->lock) {
+		value = clamp_t(int, vol->value + delta * SND_GSX1000_RING_STEP,
+				0, SND_GSX1000_VOL_STEPS);
+		changed = __snd_gsx1000_vol_set(vol, value);
+	}
+	usb_autopm_put_interface(intf);
+
+	if (changed > 0)
+		snd_ctl_notify(chip->card, SNDRV_CTL_EVENT_MASK_VALUE,
+			       &vol->list.kctl->id);
+}
+
+#if IS_REACHABLE(CONFIG_INPUT)
+static bool snd_gsx1000_ih_filter(struct input_handle *handle,
+				  unsigned int type, unsigned int code,
+				  int value)
+{
+	struct snd_gsx1000_vol *vol =
+		container_of(handle->handler, struct snd_gsx1000_vol, ih);
+
+	if (type != EV_KEY ||
+	    (code != KEY_VOLUMEUP && code != KEY_VOLUMEDOWN))
+		return false;
+
+	/* Act on presses only; swallow releases and repeats as well */
+	if (value == 1) {
+		atomic_add(code == KEY_VOLUMEUP ? 1 : -1, &vol->ring_delta);
+		/* Freezable, so it does not run across system suspend/resume */
+		queue_work(system_freezable_wq, &vol->ring_work);
+	}
+	return true;
+}
+
+static bool snd_gsx1000_ih_match(struct input_handler *handler,
+				 struct input_dev *dev)
+{
+	struct snd_gsx1000_vol *vol =
+		container_of(handler, struct snd_gsx1000_vol, ih);
+	struct usb_device *snd_dev = vol->list.mixer->chip->dev;
+	struct device *parent;
+
+	/* Only the HID interface of this very card, not an identical one */
+	for (parent = dev->dev.parent; parent; parent = parent->parent) {
+		if (parent == &snd_dev->dev)
+			return true;
+	}
+	return false;
+}
+
+static void snd_gsx1000_ih_register(struct snd_gsx1000_vol *vol)
+{
+	struct usb_mixer_interface *mixer = vol->list.mixer;
+	struct input_device_id *id = &vol->id_table[0];
+	int err;
+
+	id->flags = INPUT_DEVICE_ID_MATCH_VENDOR | INPUT_DEVICE_ID_MATCH_PRODUCT |
+		    INPUT_DEVICE_ID_MATCH_EVBIT | INPUT_DEVICE_ID_MATCH_KEYBIT;
+	id->vendor = USB_ID_VENDOR(mixer->chip->usb_id);
+	id->product = USB_ID_PRODUCT(mixer->chip->usb_id);
+	id->evbit[BIT_WORD(EV_KEY)] = BIT_MASK(EV_KEY);
+	id->keybit[BIT_WORD(KEY_VOLUMEUP)] = BIT_MASK(KEY_VOLUMEUP);
+
+	vol->ih.filter = snd_gsx1000_ih_filter;
+	vol->ih.match = snd_gsx1000_ih_match;
+	vol->ih.connect = snd_usb_ih_connect;
+	vol->ih.disconnect = snd_usb_ih_disconnect;
+	vol->ih.name = "snd-usb-gsx1000-ring";
+	vol->ih.id_table = vol->id_table;
+
+	err = input_register_handler(&vol->ih);
+	if (err)
+		usb_audio_warn(mixer->chip,
+			       "GSX 1000: cannot register ring handler: %d\n", err);
+	else
+		vol->ih_registered = true;
+}
+#else
+static void snd_gsx1000_ih_register(struct snd_gsx1000_vol *vol) {}
+#endif /* IS_REACHABLE(CONFIG_INPUT) */
+
+/* Stop handling the ring; safe to call more than once */
+static void snd_gsx1000_ring_stop(struct snd_gsx1000_vol *vol)
+{
+#if IS_REACHABLE(CONFIG_INPUT)
+	if (vol->ih_registered) {
+		input_unregister_handler(&vol->ih);
+		vol->ih_registered = false;
+	}
+#endif
+	cancel_work_sync(&vol->ring_work);
+}
+
+/*
+ * Called on disconnect.  The control, and vol with it, may live on while
+ * user space keeps the card open; stop swallowing the ring keys now.
+ */
+static void snd_gsx1000_mixer_disconnect(struct usb_mixer_interface *mixer)
+{
+	snd_gsx1000_ring_stop(mixer->private_data);
+}
+
 static void snd_gsx1000_vol_free(struct snd_kcontrol *kctl)
 {
 	struct snd_gsx1000_vol *vol = to_gsx1000_vol(snd_kcontrol_chip(kctl));
+	struct usb_mixer_interface *mixer = vol->list.mixer;
 
+	/* The mixer outlives the control; do not let it call back into vol */
+	if (mixer->private_data == vol) {
+		mixer->private_free = NULL;
+		mixer->private_data = NULL;
+	}
+	snd_gsx1000_ring_stop(vol);
 	mutex_destroy(&vol->lock);
 	kfree(vol);
 	kctl->private_data = NULL;
@@ -4856,6 +5003,8 @@ static int snd_gsx1000_controls_create(struct usb_mixer_interface *mixer)
 	vol->list.resume = snd_gsx1000_vol_resume;
 	vol->value = SND_GSX1000_VOL_DEFAULT;
 	mutex_init(&vol->lock);
+	INIT_WORK(&vol->ring_work, snd_gsx1000_ring_work);
+	atomic_set(&vol->ring_delta, 0);
 
 	kctl = snd_ctl_new1(&snd_gsx1000_vol_control, &vol->list);
 	if (!kctl) {
@@ -4875,6 +5024,10 @@ static int snd_gsx1000_controls_create(struct usb_mixer_interface *mixer)
 	if (err < 0)
 		usb_audio_warn(mixer->chip,
 			       "GSX 1000: cannot set initial volume: %d\n", err);
+
+	mixer->private_data = vol;
+	mixer->private_free = snd_gsx1000_mixer_disconnect;
+	snd_gsx1000_ih_register(vol);
 	return 0;
 }
 

-- 
2.56.1

