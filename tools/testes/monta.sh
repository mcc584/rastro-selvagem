#!/bin/bash
# monta.sh pasta saida.mp4 A0 A1 B0 B1 : corta as duas partes, junta com uma passagem suave de 0,4 s e põe o som
D=$1; O=$2; A0=$3; A1=$4; B0=$5; B1=$6; F=30; na=$((A1-A0)); nb=$((B1-B0)); X=0.4
off=$(python3 -c "print($na/$F-$X)"); tot=$(python3 -c "print(($na+$nb)/$F-$X)"); fim=$(python3 -c "print($tot-0.5)")
nice -n 3 ffmpeg -y -v error -framerate $F -start_number $A0 -i "$D/q%08d.png" -framerate $F -start_number $B0 -i "$D/q%08d.png" -i "$D/q.wav" -filter_complex "
[0:v]trim=end_frame=$na,setpts=PTS-STARTPTS,format=yuv444p[a];[1:v]trim=end_frame=$nb,setpts=PTS-STARTPTS,format=yuv444p[b];[a][b]xfade=transition=fade:duration=$X:offset=$off,fade=t=in:d=0.25,fade=t=out:st=$fim:d=0.5,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[v];
[2:a]asplit=2[x][y];[x]atrim=$(python3 -c "print($A0/$F)"):$(python3 -c "print($A1/$F)"),asetpts=PTS-STARTPTS[p];[y]atrim=$(python3 -c "print($B0/$F)"):$(python3 -c "print($B1/$F)"),asetpts=PTS-STARTPTS[q];[p][q]acrossfade=d=$X,afade=t=in:d=0.25,afade=t=out:st=$fim:d=0.5[s]" \
 -map "[v]" -map "[s]" -c:v libx264 -preset medium -crf 18 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 192k -movflags +faststart -shortest "$O" && ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration -of csv=p=0 "$O"
