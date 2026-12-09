From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v7 0/2] iio: light: add support for ams OSRAM TCS3430
Date: Wed, 09 Dec 2026 19:52:40 +0100
Message-Id: <20261209-iio-tcs3430-v7-0-f38e5faac109@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23RwU7DMAwG4FeZciYottM02Yn3QBzc1N2C2IqaU
 oGmvjvpONAWjr/k77cl31SWIUlWx8NNDTKlnPprCfXDQcUzX0+iU1uyQoMOAK1OqddjzGTJaOw
 q8nWosJZWFfE+SJc+723PLz85fzSvEselYpk4pzz2w9d93QTL3P/NE2ijTYdMnh3bCE+nC6e3x
 9hf1NI84dq6rcViXawIQ4smQNhbWtt6a6lYgQBsDVuWP9aurd9aWyzY1pBYgM7L3la/Fs3u5qp
 YbGomAh+AeG/d2u5udsX68gTbOjENb+w8z9+Oo/XT5AEAAA==
X-Change-ID: 20261124-iio-tcs3430-2f53879527ed
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Matti Vaittinen <mazziesaccount@gmail.com>, linux-iio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796842535; l=5765;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=V8pPstXfUs4W37ZhcJ7dllYV1SShWvY5W4DuEBsSEzE=;
 b=/yJ+GS2PSV4AKk216KUzNZLMvk1KoKASWibJgwXX1sCmmKWaPqInGvgP1mSmXy3UWqcWppIqD
 NfRIIlqjFmbACW7uw1FtSlPTjl/bYmJQ0zPZqFUH7DKsnDtHJdlxkzg
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Devicetree binding documentation and an IIO driver for the ams OSRAM
TCS3430 ambient light and CIE 1931 XYZ tristimulus color sensor.

Tested on Microsoft Surface Pro X SQ2 (SC8180X), where the sensor is
connected on I2C at 0x39 and used for ambient light sensing.

---
Changes in v7:
- Drop the debug message for an out-of-range compensating gain and
  describe the helper's fallback in a comment instead (Andy Shevchenko,
  Jonathan Cameron).
- Use the first channel's gts for integration time handling and explain
  why one channel is enough for the gain compensation (Matti Vaittinen).
- Document why the gain and integration time selectors are kept in the
  driver data (Matti Vaittinen).
- Add Matti Vaittinen's Reviewed-by from v5.
- Re-tested on a Surface Pro X SQ2: probe, raw readings, and all
  integration times and scales including 128x.
- Sorry for sending v6 while v5 was still being discussed; this version
  follows where that discussion ended up.
- Link to v6: https://patch.msgid.link/20261207-iio-tcs3430-v6-0-85274d6e0baa@gmail.com

Changes in v6:
- Replace struct tcs3430_scale_spec with a direct 2D int array and
  declare loop index 'i' locally in tcs3430_probe() (Andy Shevchenko).
- Document and clarify the minimum-gain clamping fallback when
  !gain_in_range in tcs3430_set_itime() (Andy Shevchenko).
- Drop REGCACHE_MAPLE in favor of explicit rd_table/wr_table and
  re-run tcs3430_init_hw() on resume so register cache cannot desync on
  partial multi-write failures.
- Set AGAIN = 64x before asserting HGAIN (and clear HGAIN before
  lowering AGAIN) per datasheet CFG2 restrictions, with single-register
  hardware rollback on second-write failure.
- Link to v5: https://patch.msgid.link/20261206-iio-tcs3430-v5-0-2b7a3318913a@gmail.com

Changes in v5:
- Split per-channel IIO_CHAN_INFO_SCALE handling using per-channel
  struct iio_gts instances (Matti Vaittinen) so in_illuminance_scale
  reports lux/count while in_intensity_{x,y,z}_scale and
  in_intensity_ir_scale report (nW/m^2)/count per
  Documentation/ABI/testing/sysfs-bus-iio and datasheet Figure 8 (2700 K
  warm-white and 730 nm far-red optical characteristics), including the
  distinct X, Y, and Z filter sensitivities (Jonathan Cameron).
- Switch illuminance max_scale to the bare-sensor datasheet Figure 8
  value rather than board cover-glass attenuated CPL.
- Drop Andy Shevchenko's Reviewed-by from patch 2/2 due to the
  per-channel GTS changes.
- Link to v4: https://patch.msgid.link/20261128-iio-tcs3430-v4-0-14d03e411f8e@gmail.com

Changes in v4:
- Expose IIO_CHAN_INFO_SCALE via info_mask_shared_by_all across both the
  illuminance and intensity (X, Y, Z, IR1) channels since hardware gain
  and integration time scale all channels together (Jonathan Cameron).
- Replace <linux/device.h> with <linux/dev_printk.h> and
  <linux/device/devres.h>, and add blank lines before final return
  statements (Jonathan Cameron).
- Move devm_regulator_get_enable(dev, "vdd") after devm_iio_device_alloc()
  in tcs3430_probe() so hardware power is not touched on allocation failure
  (Andy Shevchenko).
- Pick up Andy Shevchenko's Reviewed-by on patch 2/2.
- Link to v3: https://patch.msgid.link/20261127-iio-tcs3430-v3-0-e191a40a4ae9@gmail.com

Changes in v3:
- Import the IIO_GTS_HELPER module namespace via MODULE_IMPORT_NS("IIO_GTS_HELPER")
  so modular builds (CONFIG_TCS3430=m) pass modpost.
- Enable REGCACHE_MAPLE with a volatile register table (0x92..0x9b) and
  regcache_cache_only()/regcache_mark_dirty()/regcache_sync() across
  suspend/resume (Andy Shevchenko).
- Align Kconfig tristate prompt, top driver comment, and MODULE_DESCRIPTION(),
  and keep driver-separation rationale in the commit message rather than
  Kconfig help (Andy Shevchenko).
- Simplify tcs3430_set_scale() to drop the keep_time boolean, rename
  in_range to gain_in_range in tcs3430_set_itime(), use local regmap
  variables for readability, add blank lines after guard(mutex)(), and
  keep dev_dbg()/DEFINE_SIMPLE_DEV_PM_OPS() on single lines (Andy Shevchenko).
- Link to v2: https://lore.kernel.org/r/20261126-iio-tcs3430-v2-0-6c5329d20919@gmail.com

Changes in v2:
- Replace hardwaregain control with standard IIO _scale and configurable
  integration time using the IIO GTS helper (Jonathan Cameron).
- Hold data->lock across the entire IIO_CHAN_INFO_SCALE path in
  tcs3430_read_raw() (Jonathan Cameron).
- Convert register I/O to regmap_i2c (Joshua Crofts).
- Wrap guard(mutex) declarations in tcs3430_read_raw() switch cases in
  enclosing blocks to fix Clang -Wjump-misses-init / cleanup scoping
  (kernel test robot, Joshua Crofts).
- Use switch(mask) in tcs3430_read_avail() and tcs3430_write_raw(), and
  drop unused linux/mod_devicetable.h include (Joshua Crofts).
- Drop redundant L: mailing-list line from MAINTAINERS (Joshua Crofts).
- Pick up Krzysztof Kozlowski's Reviewed-by on dt-bindings.
- Link to v1: https://patch.msgid.link/20261124-iio-tcs3430-v1-0-0f2a38a6a4c1@gmail.com

---
Robert Ijtsma (2):
      dt-bindings: iio: light: add ams OSRAM TCS3430
      iio: light: add ams OSRAM TCS3430 XYZ and ambient light sensor driver

 .../devicetree/bindings/iio/light/ams,tcs3430.yaml |  52 ++
 MAINTAINERS                                        |   6 +
 drivers/iio/light/Kconfig                          |  12 +
 drivers/iio/light/Makefile                         |   1 +
 drivers/iio/light/tcs3430.c                        | 637 +++++++++++++++++++++
 5 files changed, 708 insertions(+)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261124-iio-tcs3430-2f53879527ed

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

