import { readConfig } from "./config.ts";
import { Store } from "./store.ts";
const store = new Store(readConfig());
const [command, value] = process.argv.slice(2);
if (command === "invite") console.log(store.invite());
else if (command === "list")
  console.table(store.db.prepare("SELECT id,expires FROM devices").all());
else if (command === "revoke" && value)
  console.log(
    store.db.prepare("DELETE FROM devices WHERE id=?").run(value).changes,
  );
else if (command === "pause-invites") store.db.exec("DELETE FROM invites");
else console.log("invite | list | revoke <device-id> | pause-invites");
store.db.close();
