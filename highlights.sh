#!/usr/bin/env bash

# Script to cut highlights from futsal game and then merge them into highlight
# Usage: ./script.sh <FILE_WITH_TIMINGS> <MATCH_VIDEO> <FIRST_TEAM> <SECOND_TEAM> <DATE>
# version 01_10_2025

INPUT_FILE="$1"
INPUT_VIDEO="$2"

if [ ! -f "$INPUT_FILE"  ]; then
	echo "Error: file <$INPUT_FILE>  not found"
	exit 1
fi

if [ ! -f "$INPUT_VIDEO" ]; then
	echo "Error: video <$INPUT_VIDEO> not found"
	exit 1
fi



duration_in_seconds() {
	awk -v t="$1" '
	BEGIN {
		n=split(t,T,":")
		if(n==1) print T[1];
		if(n==2) print T[1]*60+T[2];
		else print T[1]*3600+T[2]*60+T[3];
	}
	'
}


CNT=1
TEAM_1_SCORE="0"
TEAM_2_SCORE="0"
FIRST_TEAM=$3
SECOND_TEAM=$4
CURRENT_SCORE="${FIRST_TEAM} 0\:0 ${SECOND_TEAM}"
while IFS= read -r line; do
	#We will do error handling later
	#Firstly, I want just a working solution
	read -ra tokens <<<"$line"
	START_TIME=${tokens[0]}
	END_TIME=${tokens[2]}
	START_TIME_SEC=$(duration_in_seconds "${START_TIME}")
	END_TIME_SEC=$(duration_in_seconds "${END_TIME}")
	OUTPUT_VIDEO="highlight_${CNT}.mp4"
	COPY_PARAMS="-c:v libx264 -crf 18 -preset fast -c:a aac"
	ffmpeg -nostdin -i $INPUT_VIDEO -ss $START_TIME_SEC -to $END_TIME_SEC ${COPY_PARAMS} $OUTPUT_VIDEO

	#filter for -vf 
	SCORE_FONT='fontcolor=white:fontsize=48'
	SCORE_BOX='box=1:boxcolor=black@0.5:boxborderw=10:x=20:y=20'
	VF_FILTER="drawtext=text='${CURRENT_SCORE}':${SCORE_FONT}:${SCORE_BOX}"
	
	NUM_TOKENS=${#tokens[@]}
	if [[ $NUM_TOKENS -gt 3 ]]; then
		#in ffmpeg ':' has a special meaning, so we need to modify SCORE token
		#SCORE=${tokens[3]/':'/'\:'}
		
		#Now I want to always show the score. So if a goal was scored, update scores
		IFS=':' read -r TEAM1_SCORE TEAM2_SCORE <<< "${tokens[3]}"
    		
    		CURRENT_SCORE="${FIRST_TEAM} ${TEAM1_SCORE}\:${TEAM2_SCORE}  ${SECOND_TEAM}"
		
		GOAL_TEXT=""
		#Here is also 2 cases possible: Eigentor or scored by player
		if [ ${tokens[4]} != "Eigentor" ]; then 
			TSHIRT=${tokens[-1]}
			PLAYER=""
			for((i=4; i < $NUM_TOKENS-1; i++)); do
				PLAYER+="${tokens[i]} "
			done
			GOAL_TEXT="${PLAYER} #${TSHIRT}"
			
		else
			GOAL_TEXT="Eigentor"
		fi
		#A little bit unpretty but whatever
		#the date doesm't work good because we need to proceed different formats like
		#%M:%S and %H:%M:%S 
		TEXT_SHOW_UP_SEC=$(awk -v start="$START_TIME_SEC" -v end="$END_TIME_SEC" '
			BEGIN {
				duration=end-start
				print duration-3 ", " duration
			}')
		FONT='fontcolor=white:fontsize=48'
 		BOX='box=1:boxcolor=black@0.5:boxborderw=10:x=w-tw-20:y=h-th-20'
 		#show text for 3 seconds
 		TIME="enable='between(t, ${TEXT_SHOW_UP_SEC})'"
 		GOAL_FILTER="drawtext=text='${GOAL_TEXT}':${FONT}:${BOX}:${TIME}"
 		VF_FILTER="${VF_FILTER},${GOAL_FILTER}"
	fi

	echo $VF_FILTER
	OUTPUT_VIDEO_EDITED="highlight_${CNT}_edited.mp4"
	ffmpeg -nostdin -y -i ${OUTPUT_VIDEO} -vf "${VF_FILTER}" ${COPY_PARAMS} $OUTPUT_VIDEO_EDITED
	rm $OUTPUT_VIDEO

	CNT=$((CNT + 1))
done < "$INPUT_FILE"


ls highlight_*.mp4 | sort -V | sed "s/^/file '/; s/\$/'/" > file_list.txt
ffmpeg -f concat -safe 0 -i file_list.txt -c copy -fflags +genpts "$3_$4_$5_highlights.mp4"
rm file_list.txt


#rm file_list.txt


