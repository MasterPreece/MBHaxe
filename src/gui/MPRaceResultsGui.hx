package gui;

import modes.RaceRoyaleMode;
import net.Net;
import net.NetCommands;
import hxd.res.BitmapFont;
import src.MarbleGame;
import src.ResourceLoader;
import src.Settings;
import h3d.Vector;

class MPRaceResultsGui extends GuiImage {
	public function new(roundNumber:Int, championName:String) {
		var img = ResourceLoader.getImage('data/ui/exit/black.png');
		super(img.resource.toTile());
		this.horizSizing = Width;
		this.vertSizing = Height;
		this.position = new Vector(0, 0);
		this.extent = new Vector(640, 480);

		var markerFelt32fontdata = ResourceLoader.getFileEntry("data/font/MarkerFelt.fnt");
		var markerFelt32b = new BitmapFont(markerFelt32fontdata.entry);
		@:privateAccess markerFelt32b.loader = ResourceLoader.loader;
		var markerFelt32 = markerFelt32b.toSdfFont(cast 26 * Settings.uiScale, MultiChannel);
		var markerFelt24 = markerFelt32b.toSdfFont(cast 20 * Settings.uiScale, MultiChannel);
		var markerFelt18 = markerFelt32b.toSdfFont(cast 17 * Settings.uiScale, MultiChannel);

		function loadButtonImages(path:String) {
			var normal = ResourceLoader.getResource('${path}_n.png', ResourceLoader.getImage, this.imageResources).toTile();
			var hover = ResourceLoader.getResource('${path}_h.png', ResourceLoader.getImage, this.imageResources).toTile();
			var pressed = ResourceLoader.getResource('${path}_d.png', ResourceLoader.getImage, this.imageResources).toTile();
			return [normal, hover, pressed];
		}

		var title = new GuiText(markerFelt32);
		title.position = new Vector(40, 34);
		title.extent = new Vector(560, 34);
		title.justify = Center;
		title.text.textColor = 0xFFFFFF;
		title.text.text = championName == "" ? 'Round ${roundNumber} Results' : '${championName} wins!';
		this.addChild(title);

		var localQualified = Net.isHost ? !Net.hostSpectate : !Net.clientSpectate;
		var status = new GuiText(markerFelt24);
		status.position = new Vector(40, 82);
		status.extent = new Vector(560, 28);
		status.justify = Center;
		status.text.textColor = localQualified ? 0x66FF66 : 0xFF7777;
		status.text.text = championName != "" ? "Tournament complete" : (localQualified ? "Qualified for next round" : "Eliminated");
		this.addChild(status);

		var list = new GuiMLText(markerFelt18, (s) -> markerFelt18);
		list.position = new Vector(130, 130);
		list.extent = new Vector(380, 230);
		list.text.textColor = 0xFFFFFF;
		list.text.text = buildPlayerList();
		this.addChild(list);

		var exitBtn = new GuiButton(loadButtonImages("data/ui/mp/end/exit"));
		exitBtn.position = new Vector(398, 386);
		exitBtn.extent = new Vector(49, 49);
		exitBtn.pressedAction = (e) -> {
			MarbleGame.canvas.popDialog(this);
			MarbleGame.instance.paused = false;
			MarbleGame.instance.quitMission();
			Net.disconnect();
			MarbleGame.canvas.setContent(new JoinServerGui());
		}
		this.addChild(exitBtn);

		if (Net.isHost) {
			var lobbyBtn = new GuiButton(loadButtonImages("data/ui/mp/end/lobby"));
			lobbyBtn.position = new Vector(193, 386);
			lobbyBtn.extent = new Vector(49, 49);
			lobbyBtn.pressedAction = (e) -> {
				RaceRoyaleMode.resetTournament();
				var b = Net.sendPlayerInfosBytes();
				for (client in Net.clients)
					client.sendBytes(b);
				MarbleGame.canvas.popDialog(this);
				MarbleGame.instance.quitMission();
			}
			this.addChild(lobbyBtn);

			if (championName == "") {
				var nextBtn = new GuiButton(loadButtonImages("data/ui/mp/end/restart"));
				nextBtn.position = new Vector(296, 386);
				nextBtn.extent = new Vector(49, 49);
				nextBtn.pressedAction = (e) -> {
					RaceRoyaleMode.advanceRound();
					MarbleGame.canvas.popDialog(this);
					MarbleGame.instance.quitMission();
				}
				this.addChild(nextBtn);
			}
		}
	}

	function buildPlayerList() {
		var rows = [];
		rows.push(row(Settings.highscoreName, !Net.hostSpectate));
		for (client in Net.clientIdMap) {
			rows.push(row(client.getName(), !client.spectator));
		}
		return rows.join("<br/>");
	}

	function row(name:String, qualified:Bool) {
		var color = qualified ? "#66FF66" : "#FF7777";
		var label = qualified ? "Qualified" : "Eliminated";
		return '<font color="${color}">${StringTools.htmlEscape(name)}</font><offset value="${220 * Settings.uiScale}">${label}</offset>';
	}
}
