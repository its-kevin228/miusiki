import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';

void main() {
  runApp(const MyApp());
}

class AppPalette {
  static const pink = Color(0xFFE91E63);
  static const pinkDeep = Color(0xFFB3125D);
  static const orange = Color(0xFFFFA000);
  static const yellow = Color(0xFFF5DC5D);
  static const violet = Color(0xFFA26AD8);
  static const violetDeep = Color(0xFF6C3EA1);
  static const ink = Color(0xFF111218);
  static const surface = Color(0xFFF7F6FB);
}

ThemeData buildMiusikiTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppPalette.pink,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppPalette.pink,
    secondary: AppPalette.orange,
    tertiary: AppPalette.violet,
    surface: AppPalette.surface,
    onSurface: AppPalette.ink,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppPalette.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: AppPalette.ink,
      titleTextStyle: TextStyle(
        color: AppPalette.ink,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      margin: EdgeInsets.zero,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.pink,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.violetDeep,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      selectedColor: AppPalette.yellow,
      backgroundColor: AppPalette.yellow.withValues(alpha: 0.25),
      labelStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        color: AppPalette.ink,
      ),
      side: BorderSide.none,
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Miusiki',
      theme: buildMiusikiTheme(),
      home: const LocalMusicPage(),
    );
  }
}

class LocalMusicPage extends StatefulWidget {
  const LocalMusicPage({super.key});

  @override
  State<LocalMusicPage> createState() => _LocalMusicPageState();
}

class _LocalMusicPageState extends State<LocalMusicPage> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final AudioPlayer _player = AudioPlayer();

  List<SongModel> _songs = const [];
  SongModel? _currentSong;
  bool _isLoading = true;
  bool _permissionDenied = false;
  String? _runtimeError;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    setState(() {
      _isLoading = true;
      _permissionDenied = false;
      _runtimeError = null;
    });

    try {
      final hasPermission = await _audioQuery.permissionsStatus();
      final granted = hasPermission || await _audioQuery.permissionsRequest();

      if (!granted) {
        setState(() {
          _isLoading = false;
          _permissionDenied = true;
        });
        return;
      }

      final songs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      setState(() {
        _songs = songs
            .where((song) => song.isMusic == true)
            .where(_isUserMusic)
            .toList();
        _isLoading = false;
      });
    } on MissingPluginException {
      setState(() {
        _isLoading = false;
        _runtimeError =
            'Plugin audio non charge. Fais un hot restart complet ou relance flutter run.';
      });
    } catch (_) {
      setState(() {
        _isLoading = false;
        _runtimeError = 'Erreur inattendue pendant le chargement des sons.';
      });
    }
  }

  Future<void> _playSong(SongModel song) async {
    final songUri = song.uri;
    if (songUri == null) return;

    await _player.setAudioSource(AudioSource.uri(Uri.parse(songUri)));
    await _player.play();

    setState(() {
      _currentSong = song;
    });
  }

  Future<void> _togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      if (_currentSong != null) {
        await _player.play();
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _playNext() async {
    if (_currentSong == null || _songs.isEmpty) return;
    final index = _songs.indexWhere((s) => s.id == _currentSong!.id);
    if (index == -1 || index == _songs.length - 1) return;
    await _playSong(_songs[index + 1]);
  }

  Future<void> _playPrevious() async {
    if (_currentSong == null || _songs.isEmpty) return;
    final index = _songs.indexWhere((s) => s.id == _currentSong!.id);
    if (index <= 0) return;
    await _playSong(_songs[index - 1]);
  }

  bool _isUserMusic(SongModel song) {
    final title = song.title.toLowerCase();
    final uri = (song.uri ?? '').toLowerCase();

    const blockedTitlePrefixes = ['aud', 'ptt', 'vn', 'voice'];
    const blockedUriHints = [
      'whatsapp',
      'voice notes',
      'voicenotes',
      '/recordings/',
    ];

    final blockedByTitle =
        blockedTitlePrefixes.any((prefix) => title.startsWith(prefix));
    final blockedByUri = blockedUriHints.any(uri.contains);

    return !blockedByTitle && !blockedByUri;
  }

  String _formatDuration(int? milliseconds) {
    if (milliseconds == null) return '--:--';
    final totalSeconds = (milliseconds / 1000).floor();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Miusiki'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF4DA), Color(0xFFF6EEFF), Colors.white],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/logo/music.png',
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _songs.isEmpty
                                ? 'Aucun son trouve pour le moment'
                                : '${_songs.length} sons detectes sur ton telephone',
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _buildBodyContent(),
              ),
              _buildPlayerBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBodyContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline_rounded, size: 42),
              const SizedBox(height: 12),
              const Text(
                'Permission refusee. Autorise l acces audio pour voir tes musiques.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadSongs,
                child: const Text('Reessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_runtimeError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 42),
              const SizedBox(height: 12),
              Text(
                _runtimeError!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadSongs,
                child: const Text('Reessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_songs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aucun fichier audio trouve sur ce telephone.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
      itemCount: _songs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final song = _songs[index];
        final isCurrent = _currentSong?.id == song.id;
        return Card(
          child: ListTile(
            onTap: () => _playSong(song),
            leading: CircleAvatar(
              backgroundColor:
                  isCurrent ? AppPalette.pink : AppPalette.violet.withValues(alpha: 0.25),
              child: Icon(
                isCurrent ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                color: isCurrent ? Colors.white : AppPalette.violetDeep,
              ),
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${song.artist ?? 'Artiste inconnu'} • ${_formatDuration(song.duration)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: isCurrent
                ? const Icon(Icons.equalizer_rounded, color: AppPalette.pink)
                : const Icon(Icons.play_arrow_rounded),
          ),
        );
      },
    );
  }

  Widget _buildPlayerBar() {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data?.playing ?? false;

        return Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppPalette.pink, AppPalette.pinkDeep],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33E91E63),
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.album_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _currentSong?.title ?? 'Aucun son en lecture',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _currentSong?.artist ?? 'Choisis un son dans la liste',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _playPrevious,
                icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
              ),
              IconButton(
                onPressed: _currentSong == null ? null : _togglePlayPause,
                icon: Icon(
                  isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                  color: Colors.white,
                  size: 34,
                ),
              ),
              IconButton(
                onPressed: _playNext,
                icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }
}
