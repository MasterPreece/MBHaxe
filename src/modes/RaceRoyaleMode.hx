package modes;

import net.Net;
import net.NetCommands;
import src.AudioManager;
import src.Marble;
import src.MarbleWorld;
import src.ResourceLoader;
import src.Settings;

typedef RaceFinish = {
	var clientId:Int;
	var name:String;
	var time:Float;
	var rank:Int;
}

class RaceRoyaleMode extends NullMode {
	public static var roundNumber:Int = 1;
	public static var championName:String = "";

	public var finishes:Array<RaceFinish> = [];
	var finishedByClient:Map<Int, Bool> = [];
	var qualifiedByClient:Map<Int, Bool> = [];
	var cutoffAnnounced:Bool = false;
	var roundComplete:Bool = false;

	public function new(level:MarbleWorld) {
		super(level);
	}

	public function onLocalFinish() {
		if (!level.isMultiplayer)
			return;

		var clientId = Net.isClient ? Net.clientId : 0;
		var finishClock = level.finishTime != null ? level.finishTime.gameplayClock : level.timeState.gameplayClock;

		if (Net.isHost) {
			recordFinish(clientId, Settings.highscoreName, finishClock);
		} else {
			NetCommands.finishRace(clientId, finishClock);
		}
	}

	public function recordFinish(clientId:Int, name:String, finishClock:Float) {
		if (roundComplete)
			return;
		if (finishedByClient.exists(clientId))
			return;

		var playerName = name;
		if ((playerName == null || StringTools.trim(playerName) == "") && clientId == 0)
			playerName = Settings.highscoreName;
		if ((playerName == null || StringTools.trim(playerName) == "") && Net.clientIdMap.exists(clientId))
			playerName = Net.clientIdMap[clientId].getName();
		if (playerName == null || StringTools.trim(playerName) == "")
			playerName = 'Player ${clientId}';

		finishedByClient[clientId] = true;
		var qualified = finishes.length < getQualifierCount();
		if (qualified)
			qualifiedByClient[clientId] = true;

		var finish = {
			clientId: clientId,
			name: playerName,
			time: finishClock,
			rank: finishes.length + 1
		};
		finishes.push(finish);

		var outcome = qualified ? "qualified" : "eliminated";
		var message = '<font color="#F29515">${StringTools.htmlEscape(playerName.substr(0, 20))}</font> finished #${finish.rank} in ${formatTime(finishClock)} and ${outcome}';
		NetCommands.sendServerChatMessage(message);

		if (!cutoffAnnounced && finishes.length >= getQualifierCount()) {
			cutoffAnnounced = true;
			NetCommands.sendServerChatMessage('<font color="#F29515">Qualification cutoff reached.</font>');
			completeRound();
		}
	}

	public function hasFinished(clientId:Int) {
		return finishedByClient.exists(clientId);
	}

	public function hasQualified(clientId:Int) {
		return qualifiedByClient.exists(clientId);
	}

	public function getQualifierCount() {
		var configured = level.mission.missionInfo.royalequalifiers;
		if (configured != null && StringTools.trim(configured) != "") {
			var parsed = Std.parseInt(configured);
			if (parsed != null && parsed > 0)
				return parsed;
		}

		return Std.int(Math.max(1, Math.ceil(getActivePlayerCount() / 2)));
	}

	function getActivePlayerCount() {
		var count = Net.hostSpectate ? 0 : 1;
		for (client in Net.clientIdMap) {
			if (!client.spectator)
				count++;
		}
		return Std.int(Math.max(1, count));
	}

	function completeRound() {
		if (roundComplete || !Net.isHost)
			return;

		roundComplete = true;
		championName = "";

		if (getQualifiedCount() == 0) {
			if (!Net.hostSpectate)
				qualifiedByClient[0] = true;
			for (id => client in Net.clientIdMap) {
				if (!client.spectator)
					qualifiedByClient[id] = true;
			}
		}

		if (!qualifiedByClient.exists(0))
			Net.hostSpectate = true;
		for (id => client in Net.clientIdMap) {
			if (!qualifiedByClient.exists(id))
				client.spectator = true;
		}

		var survivors = getSurvivorNames();
		if (survivors.length == 1)
			championName = survivors[0];

		var b = Net.sendPlayerInfosBytes();
		for (client in Net.clients) {
			client.sendBytes(b);
		}

		if (level.finishTime == null)
			level.finishTime = level.timeState.clone();
		for (marble in level.marbles) {
			marble.setMode(Finish);
			level.cancel(@:privateAccess marble.oobSchedule);
		}

		AudioManager.playSound(ResourceLoader.getResource("data/sound/firewrks.wav", ResourceLoader.getAudio, @:privateAccess level.soundResources));
		level.setCursorLock(false);
		NetCommands.showRaceResults(roundNumber, championName);
	}

	function getQualifiedCount() {
		var count = 0;
		for (id in qualifiedByClient.keys())
			count++;
		return count;
	}

	function getSurvivorNames() {
		var survivors = [];
		if (!Net.hostSpectate)
			survivors.push(Settings.highscoreName);
		for (client in Net.clientIdMap) {
			if (!client.spectator)
				survivors.push(client.getName());
		}
		return survivors;
	}

	public static function resetTournament() {
		roundNumber = 1;
		championName = "";
		Net.hostSpectate = false;
		Net.clientSpectate = false;
		for (client in Net.clientIdMap) {
			client.spectator = false;
		}
	}

	public static function advanceRound() {
		roundNumber++;
		championName = "";
	}

	override function onRestart() {
		finishes = [];
		finishedByClient = [];
		qualifiedByClient = [];
		cutoffAnnounced = false;
		roundComplete = false;
		super.onRestart();
	}

	override function onTimeExpire() {
		if (Net.isHost)
			completeRound();
	}

	override function onClientRestart() {
		finishes = [];
		finishedByClient = [];
		qualifiedByClient = [];
		cutoffAnnounced = false;
		roundComplete = false;
	}

	static function formatTime(time:Float) {
		var minutes = Std.int(time / 60);
		var seconds = time - minutes * 60;
		var millis = Std.int((seconds - Std.int(seconds)) * 1000);
		var secondString = Std.string(Std.int(seconds));
		while (secondString.length < 2)
			secondString = "0" + secondString;
		var milliString = Std.string(millis);
		while (milliString.length < 3)
			milliString = "0" + milliString;
		return '${minutes}:${secondString}.${milliString}';
	}
}
