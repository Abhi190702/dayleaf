"""Run separate signed-byte and Flutter integration tests on a disposable PR AVD."""
import os
import subprocess
import device as d

if os.getenv("GITHUB_ACTIONS") != "true" or d.package != "app.dayleaf.dayleaf.dev":
    raise RuntimeError("Only a CI debug installation may run this test")

# d.run requires an empty synthetic emulator and installs this job's debug APK.
d.run()
serial = os.environ["ANDROID_SERIAL"]
if serial != "emulator-5554" or d.shell("getprop", "ro.kernel.qemu").strip() != "1":
    raise RuntimeError("Disposable test phone required")
if d.shell("pm", "clear", d.package).strip() != "Success":
    raise RuntimeError("Could not reset the test records we just created")
subprocess.run(["flutter", "test", "--no-pub", "integration_test/app_test.dart", "-d", serial],
               cwd="apps/mobile", check=True)
