From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 04:30:05 -0500
Subject: [PATCH] selftests/proc: test EOF, pread(), and write() on
 /proc/self/wchan
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-selftests-proc-wchan-v1-1-d23a0151859b@mailum.com>
X-B4-Tracking: v=1; b=H4sIAJzDOGsC/x2MwQqDQAwFf0VybiAGpNRfEQ+Lvm0DZZWNaEH23
 117HJiZkxzZ4NQ3J2Xs5rakCu2joekT0htsc2VS0ae0ouz4xg2+Oa95mfi4LYZ2KkG6V4igmq4
 Z0X7/7TCWcgHOob3GZgAAAA==
X-Change-ID: 20270102-selftests-proc-wchan-e2520a059afe
To: Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798882241; l=1500;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=RSvwOgYMYjMelyiDGWMVAgjM+YNwftaJCQ366RDIjnw=;
 b=h0sXs//XarWJkVlGHRNiM4ewnOqz8yBXEirQvJ4B10gLy9bN52QkQai2ULLYuu+mFxdgYHXSr
 c6O0jnFJ5iNA1WKnk5bNTHJ3qlJoMCdEfoTs5hvZ0Bxzhq+DXYCO6oQ
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Make proc-self-wchan check that reading past the first byte hits EOF,
pread() works at offsets 0 and 1, and writing to the read-only fd fails
instead of stopping after a single read().

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 tools/testing/selftests/proc/proc-self-wchan.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/tools/testing/selftests/proc/proc-self-wchan.c b/tools/testing/selftests/proc/proc-self-wchan.c
index b467b98a457d4809095eb0b8c967d24bc80b0538..ceeb45fd4c1730421c4465babd39f0e2be841bfa 100644
--- a/tools/testing/selftests/proc/proc-self-wchan.c
+++ b/tools/testing/selftests/proc/proc-self-wchan.c
@@ -13,6 +13,7 @@
  * ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
  * OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
  */
+#define _XOPEN_SOURCE 500
 #include <sys/types.h>
 #include <sys/stat.h>
 #include <fcntl.h>
@@ -36,5 +37,18 @@ int main(void)
 		return 1;
 	if (buf[0] != '0')
 		return 1;
+	if (read(fd, buf, sizeof(buf)) != 0)
+		return 1;
+
+	if (pread(fd, buf, sizeof(buf), 1) != 0)
+		return 1;
+	buf[0] = '\0';
+	if (pread(fd, buf, sizeof(buf), 0) != 1 || buf[0] != '0')
+		return 1;
+
+	if (write(fd, "0", 1) != -1 || errno != EBADF)
+		return 1;
+
+	close(fd);
 	return 0;
 }

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-selftests-proc-wchan-e2520a059afe

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

