From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 21 Dec 2026 10:16:05 +0000
Subject: [PATCH v2 10/11] iio: ABI: add docs for admv1355 sysfs entries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-admv1355-driver-v2-10-c8e081967204@analog.com>
References: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
In-Reply-To: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
To: George Mois <george.mois@analog.com>, linux-iio@vger.kernel.org, 
 linux@analog.com, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=12165;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=HKkmHI5N6HQ4SlPvxP5tJuLErmTVr7YPWTphhgcyUTg=;
 b=93diAo1v3MZXx++B2aFQMrB/MdGB7LZGzPW4z7dWiAWsfdEtVLLwF8vzGzhVxAiKwCx4Vmccn
 5I6qFA8HX+DAGmjdbMEKmpSMK7yMEaKfKkr79OfJhlzEa62nrbHTAY2
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the device-specific sysfs attributes of the ADMV1355 driver:

- band selection for channels served by per-band signal chains.
- mixer sideband selection for the LO channel.
- unscaled I/Q phase calibration.
- calibbias_calibration, to run the automatic offset calibration of a
  channel, such as the LO leakage nulling.
- filter_preset and hardwaregain_preset, to select the predefined
  settings, such as the LUT entries, applied by the device.
- filter_low_pass_raw and filter_high_pass_raw, the unscaled settings
  of filters whose cutoff frequency is not characterized for each
  setting.

Extend the generic filter_type ABI to altvoltage channels, add the
"narrowband" value, and describe "wideband" for tunable filters, as
used by the LO harmonic-reject filters.

Also document the standard attributes of altvoltage channels that the
driver creates: add them to the generic hardwaregain, label and
calibbias_available entries, and add an entry for the frequency of
altvoltage inputs.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 Documentation/ABI/testing/sysfs-bus-iio            |  37 +++++++-
 .../ABI/testing/sysfs-bus-iio-frequency-admv1355   | 105 +++++++++++++++++++++
 MAINTAINERS                                        |   1 +
 3 files changed, 140 insertions(+), 3 deletions(-)

diff --git a/Documentation/ABI/testing/sysfs-bus-iio b/Documentation/ABI/testing/sysfs-bus-iio
index 83eb616862ea..269ea5c5264f 100644
--- a/Documentation/ABI/testing/sysfs-bus-iio
+++ b/Documentation/ABI/testing/sysfs-bus-iio
@@ -576,6 +576,8 @@ Description:
 		for gyroscope)/
 
 What:		/sys/bus/iio/devices/iio:deviceX/in_accel_calibbias_available
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_calibbias_available
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_calibbias_available
 What:		/sys/bus/iio/devices/iio:deviceX/in_anglvel_calibbias_available
 What:		/sys/bus/iio/devices/iio:deviceX/in_temp_calibbias_available
 What:		/sys/bus/iio/devices/iio:deviceX/in_proximity_calibbias_available
@@ -718,6 +720,9 @@ Description:
 		yield value with any standardized unit.
 
 What:		/sys/bus/iio/devices/iio:deviceX/out_voltageY_hardwaregain
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_hardwaregain
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_hardwaregain
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_hardwaregain
 What:		/sys/bus/iio/devices/iio:deviceX/in_intensity_hardwaregain
 What:		/sys/bus/iio/devices/iio:deviceX/in_intensity_red_hardwaregain
 What:		/sys/bus/iio/devices/iio:deviceX/in_intensity_green_hardwaregain
@@ -731,11 +736,15 @@ Description:
 		<type>_hardwaregain is used.
 
 What:		/sys/bus/iio/devices/iio:deviceX/in_intensity_hardwaregain_available
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_hardwaregain_available
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_hardwaregain_available
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_hardwaregain_available
 KernelVersion:	5.10
 Contact:	linux-iio@vger.kernel.org
 Description:
-		Lists all available hardware applied gain factors. Shared across all
-		channels.
+		Lists all available hardware applied gain factors, shared across
+		all channels of the type, or of channel Y if the attribute name
+		includes its index.
 
 What:		/sys/.../in_accel_filter_low_pass_3db_frequency
 What:		/sys/.../in_magn_filter_low_pass_3db_frequency
@@ -839,6 +848,13 @@ Description:
 		operation. Y may be suppressed if all outputs are controlled
 		together.
 
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_frequency
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Frequency of the signal at input channel Y, in Hz, such as the
+		local oscillator (LO) input of a mixer.
+
 What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_frequency
 What:		/sys/bus/iio/devices/iio:deviceX/out_altcurrentY_frequency
 KernelVersion:	3.4.0
@@ -2190,8 +2206,13 @@ Description:
 		Raw counter device counters direction for channel Y.
 
 What:		/sys/bus/iio/devices/iio:deviceX/in_altcurrentY_label
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_label
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_label
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_label
+What:		/sys/bus/iio/devices/iio:deviceX/in_tempY_label
 What:		/sys/bus/iio/devices/iio:deviceX/in_voltageY_label
 What:		/sys/bus/iio/devices/iio:deviceX/out_altcurrentY_label
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_label
 What:		/sys/bus/iio/devices/iio:deviceX/out_voltageY_label
 KernelVersion:	5.8
 Contact:	linux-iio@vger.kernel.org
@@ -2204,6 +2225,8 @@ Description:
 What:		/sys/bus/iio/devices/iio:deviceX/in_voltageY_parent
 What:		/sys/bus/iio/devices/iio:deviceX/out_voltageY_parent
 What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_parent
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_parent
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_parent
 What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_parent
 What:		/sys/bus/iio/devices/iio:deviceX/in_currentY_parent
 What:		/sys/bus/iio/devices/iio:deviceX/out_currentY_parent
@@ -2472,6 +2495,7 @@ Description:
 
 What:		/sys/bus/iio/devices/iio:deviceX/filter_type_available
 What:		/sys/bus/iio/devices/iio:deviceX/in_voltage-voltage_filter_type_available
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_filter_type_available
 KernelVersion:	6.1
 Contact:	linux-iio@vger.kernel.org
 Description:
@@ -2509,10 +2533,17 @@ Description:
 		* "sinc6" - The digital sinc6 filter. balance between noise
 		  rejection and settling time.
 		* "wideband" - filter with wideband low ripple passband
-		  and sharp transition band.
+		  and sharp transition band. For tunable filters, a setting
+		  covering a wide frequency range, for signals whose frequency
+		  changes continuously, at the expense of rejection.
+		* "narrowband" - Tunable filter set for a narrow frequency
+		  range around the signal, for the best rejection of
+		  unwanted content. Needs retuning when the signal frequency
+		  changes.
 
 What:		/sys/bus/iio/devices/iio:deviceX/filter_type
 What:		/sys/bus/iio/devices/iio:deviceX/in_voltageY-voltageZ_filter_type
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_filter_type
 KernelVersion:	6.1
 Contact:	linux-iio@vger.kernel.org
 Description:
diff --git a/Documentation/ABI/testing/sysfs-bus-iio-frequency-admv1355 b/Documentation/ABI/testing/sysfs-bus-iio-frequency-admv1355
new file mode 100644
index 000000000000..9ea7bc484127
--- /dev/null
+++ b/Documentation/ABI/testing/sysfs-bus-iio-frequency-admv1355
@@ -0,0 +1,105 @@
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_band
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_band
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Select the frequency band of the channel, when the channel is
+		served by separate signal chains, each covering a frequency
+		band. Valid values are listed in the corresponding
+		_band_available attribute.
+
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_band_available
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_band_available
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		List of frequency bands supported by the channel, for example
+		"low" and "high".
+
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_sideband
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Select which mixing product of the local oscillator (LO)
+		channel is kept at the mixer output: "lower" for the product
+		below the LO frequency, "upper" for the product above it. The
+		other product is rejected as the image.
+
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_sideband_available
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		List of supported sidebands: "lower" and "upper".
+
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_i_calibphase
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_q_calibphase
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Unscaled phase calibration of the in-phase (I) or quadrature
+		(Q) component of the channel, used to correct quadrature phase
+		imbalance, for example to improve image rejection.
+
+What:		/sys/bus/iio/devices/iio:deviceX/in_altvoltageY_calibbias_calibration
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Write 1 to run the automatic offset calibration of the channel,
+		for example LO leakage nulling of a local oscillator (LO)
+		channel. The offsets found by the calibration are applied by
+		the device, and may not be reflected in the calibbias
+		attributes of the channel components. Writing one of those
+		attributes afterwards replaces all the calibrated offsets of
+		the channel with the values of those attributes. Returns
+		-EOPNOTSUPP if the calibration is not supported by the device
+		configuration.
+
+What:		/sys/bus/iio/devices/iio:deviceX/filter_preset
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_hardwaregain_preset
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Index of the predefined filter settings, or hardwaregain, preset
+		applied by the device, such as an entry of a device lookup table
+		(LUT). Writing a non-negative index applies that preset, and
+		writing a negative value stops applying presets, reading back
+		as -1. Writing an index returns -ENODATA while the presets are
+		not loaded. If the presets are selected by hardware, such as
+		input pins or a sequencer, writing a non-negative index enables
+		them, along with any part of the selection that the hardware
+		does not make, such as a LUT page, and reading returns the
+		preset currently applied. While a preset is applied, reading
+		the attributes of the settings it controls returns the applied
+		values, or -EBUSY if a value cannot be represented by the
+		attribute, and writing them returns -EBUSY, unless the device
+		can override the preset for that setting: the written value
+		then applies until a preset is written again.
+
+What:		/sys/bus/iio/devices/iio:deviceX/filter_preset_available
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_hardwaregain_preset_available
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Range of valid presets, given as [min step max], where -1
+		stands for no preset.
+
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_filter_low_pass_raw
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_filter_high_pass_raw
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Unscaled setting of a controllable low pass or high pass
+		filter applied to the channel, for filters whose cutoff
+		frequency is not characterized for each setting, so that
+		filter_low_pass_3db_frequency or filter_high_pass_3db_frequency
+		cannot be provided. How the setting relates to the cutoff
+		frequency is device specific. The valid settings are given by
+		the corresponding _available attribute.
+
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_filter_low_pass_raw_available
+What:		/sys/bus/iio/devices/iio:deviceX/out_altvoltageY_filter_high_pass_raw_available
+KernelVersion:	7.5
+Contact:	linux-iio@vger.kernel.org
+Description:
+		Range of valid unscaled filter settings, given as
+		[min step max].
diff --git a/MAINTAINERS b/MAINTAINERS
index aa81bd248658..47ac77ddc649 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -1897,6 +1897,7 @@ ANALOG DEVICES INC ADMV1355 DRIVER
 M:	Rodrigo Alencar <rodrigo.alencar@analog.com>
 S:	Supported
 W:	https://ez.analog.com/linux-software-drivers
+F:	Documentation/ABI/testing/sysfs-bus-iio-frequency-admv1355
 F:	Documentation/devicetree/bindings/iio/frequency/adi,admv1355.yaml
 F:	drivers/iio/frequency/admv1355.c
 

-- 
2.43.0

