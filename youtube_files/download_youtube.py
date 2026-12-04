import shutil
import sys
from time import sleep
import yt_dlp
import threading
import os
import argparse
import concurrent.futures


def safe_name(title):
    # "/" would create sub-folders; same substitute yt-dlp uses. Other chars kept so existing names don't change.
    return str(title).replace("/", "⧸")


# Function to extract playlist information using yt-dlp
def extract_playlist_info(playlist_url, output_format, is_id_needed):
    ydl_opts = {
        "quiet": True,
        "extract_flat": True,
        "dump_single_json": True,
    }
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        playlist_info = ydl.extract_info(playlist_url, download=False)

    video_entries = []
    # Trust yt-dlp's result type, not the URL text: channel URLs are playlists too.
    if playlist_info.get("_type") == "playlist":
        playlist_id = playlist_info["id"]
        playlist_title = safe_name(playlist_info["title"])
        entries = list(playlist_info.get("entries") or [])
        playlist_count = str(len(entries))
        for idx, entry in enumerate(entries):
            final_output_path = f"playlists/{playlist_title}[_id_]{playlist_id}/{str(idx+1).zfill(len(playlist_count))}-{safe_name(entry.get('title'))}-{entry.get('id')}.{output_format}"
            if not is_id_needed:
                final_output_path = f"playlists/{playlist_title}[_id_]{playlist_id}/{safe_name(entry.get('title'))}-{entry.get('id')}.{output_format}"
            video_details = {
                "id": entry.get("id"),
                "title": entry.get("title"),
                "url": entry.get("url"),
                "output_path": final_output_path
            }
            video_entries.append(video_details)
    else:
        video_details = {
            "id": playlist_info.get("id"),
            "title": playlist_info.get("title"),
            "url": playlist_info.get("webpage_url") or f"https://www.youtube.com/watch?v={playlist_info.get('id')}",
            "output_path": f"individual_downloads/{safe_name(playlist_info.get('title'))}[_id_]{playlist_info.get('id')}.{output_format}",
        }
        video_entries.append(video_details)

    return video_entries


# Lock for thread-safe file writing
lock = threading.Lock()


def parse_args():
    parser = argparse.ArgumentParser(
        description="Download YouTube videos and playlists."
    )
    parser.add_argument("--download_path", help="Path to download", default=os.getcwd())
    parser.add_argument("--youtube_url", help="YouTube URL", required=True)
    parser.add_argument(
        "--output_format",
        help="Output format (avi, flv, mkv, mov, mp4, webm)",
        default="mkv",
    )
    parser.add_argument("--max_workers", help="Number of threads to use", default=5)
    parser.add_argument("--is_id_needed", help="Add ID to the file name", default=1)
    parser.add_argument("--audio_only", help="Download audio only, as mp3 (0 or 1)", default=0)
    return parser.parse_args()


def fetch_data(video_entry, output_format, download_path, audio_only=False):
    print(f"Downloading: {video_entry['title']} ({video_entry['url']})")
    output_file_path = os.path.join(download_path, video_entry["output_path"])
    output_dir = os.path.dirname(output_file_path)

    with lock:
        if not os.path.exists(output_dir):
            os.makedirs(output_dir)

    # embed_* are CLI-only flags (ignored by the Python API); these are the postprocessors they map to.
    postprocessors = []
    if audio_only:
        postprocessors.append({"key": "FFmpegExtractAudio", "preferredcodec": "mp3", "preferredquality": "0"})
    postprocessors.append({"key": "FFmpegMetadata", "add_chapters": True, "add_metadata": True})
    can_embed_thumbnail = output_format in ("mp3", "mkv", "mp4", "mov")
    if can_embed_thumbnail:
        postprocessors.append({"key": "EmbedThumbnail", "already_have_thumbnail": False})

    ydl_opts = {
        "format": "bestaudio/best" if audio_only else "bestvideo*+bestaudio/best",
        # "%" is template syntax in outtmpl, so titles like "100%" must be escaped; ext comes from yt-dlp.
        "outtmpl": os.path.splitext(output_file_path)[0].replace("%", "%%") + ".%(ext)s",
        "writethumbnail": can_embed_thumbnail,
        "postprocessors": postprocessors,
        "merge_output_format": None if audio_only else output_format,
        "ffmpeg_location": shutil.which("ffmpeg"),
        "external_downloader": shutil.which("aria2c"),
        "external_downloader_args": [
            "--max-concurrent-downloads=16",
            "--max-connection-per-server=8",
            "--split=5",
        ],
        "audio_quality": 0,
    }
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        ydl.download([video_entry["url"]])


def main():
    args = parse_args()
    youtube_url = args.youtube_url
    download_path = args.download_path
    output_format = args.output_format
    if not str(args.max_workers).isdecimal():
        print("Max Workers should be a number")
        sys.exit(1)
    max_workers = int(args.max_workers)
    if not str(args.is_id_needed).isdecimal():
        print("ID should be a number")
        sys.exit(1)
    is_id_needed = bool(int(args.is_id_needed))
    if not str(args.audio_only).isdecimal():
        print("Audio only should be a number")
        sys.exit(1)
    audio_only = bool(int(args.audio_only))
    if audio_only:
        output_format = "mp3"
    print(f"Downloading to: {download_path}")
    print(f"Output format: {output_format}")
    print(f"Max workers: {max_workers}")
    print(f"Is ID needed: {is_id_needed}")


    video_entries = extract_playlist_info(youtube_url, output_format,is_id_needed)

    with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as executor:
        futures = [
            executor.submit(fetch_data, entry, output_format, download_path, audio_only)
            for entry in video_entries
        ]
        failed = 0
        for future in concurrent.futures.as_completed(futures):
            try:
                future.result()
            except Exception as e:
                failed += 1
                print(f"Error: {e}")
    if failed:
        print(f"{failed}/{len(futures)} downloads failed")
        sys.exit(1)


if __name__ == "__main__":
    main()
