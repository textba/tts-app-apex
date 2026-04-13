/**
 * TTSService.cls
 *
 * Service layer for TTS operations demonstrating Apex patterns:
 * - Queueable interface for async processing
 * - Platform Event publishing
 * - Bulk-safe processing
 * - Custom Settings access
 */
public with sharing class TTSService {

    // ── Queueable: Async Video Generation ──────────────────────────
    public class VideoGenerationJob implements Queueable, Database.AllowsCallouts {

        private String audioId;
        private String text;
        private String orientation;
        private String resolution;

        public VideoGenerationJob(String audioId, String text, String orientation, String resolution) {
            this.audioId     = audioId;
            this.text        = text;
            this.orientation = orientation;
            this.resolution  = resolution;
        }

        public void execute(QueueableContext ctx) {
            // In production, this would:
            // 1. Retrieve audio from ContentVersion
            // 2. Call an external video rendering service
            // 3. Store the result back as a ContentVersion
            // 4. Publish a Platform Event to notify the UI

            TTS_Video_Ready__e event = new TTS_Video_Ready__e(
                Audio_Id__c  = this.audioId,
                Video_Url__c = '/static/audio/' + this.audioId + '.mp4',
                Status__c    = 'Complete'
            );
            EventBus.publish(event);
        }
    }

    // ── Batch: History Cleanup ─────────────────────────────────────
    public class HistoryCleanupBatch implements Database.Batchable<SObject> {

        public Database.QueryLocator start(Database.BatchableContext ctx) {
            DateTime cutoff = DateTime.now().addDays(-30);
            return Database.getQueryLocator([
                SELECT Id FROM TTS_History__c
                WHERE CreatedDate < :cutoff
            ]);
        }

        public void execute(Database.BatchableContext ctx, List<TTS_History__c> scope) {
            delete scope;
        }

        public void finish(Database.BatchableContext ctx) {
            System.debug('History cleanup complete.');
        }
    }

    // ── Utility: Resolution Map ────────────────────────────────────
    public static Map<String, List<Integer>> getResolutionMap() {
        return new Map<String, List<Integer>>{
            'landscape_720p'  => new List<Integer>{ 1280, 720 },
            'landscape_1080p' => new List<Integer>{ 1920, 1080 },
            'portrait_720p'   => new List<Integer>{ 720, 1280 },
            'portrait_1080p'  => new List<Integer>{ 1080, 1920 }
        };
    }

    public static List<Integer> getResolution(String orientation, String resolution) {
        String key = orientation + '_' + resolution;
        Map<String, List<Integer>> resMap = getResolutionMap();
        if (resMap.containsKey(key)) {
            return resMap.get(key);
        }
        return new List<Integer>{ 1080, 1920 }; // default portrait 1080p
    }

    // ── Utility: Text Chunking for TTS ─────────────────────────────
    public static List<String> splitSentences(String text) {
        List<String> sentences = new List<String>();
        // Apex Pattern/Matcher for sentence splitting
        Pattern p = Pattern.compile('(?<=[.!?])\\s+');
        List<String> parts = p.split(text.trim());
        for (String part : parts) {
            if (String.isNotBlank(part)) {
                sentences.add(part);
            }
        }
        return sentences;
    }

    // ── Invocable: Flow/Process Builder Integration ────────────────
    @InvocableMethod(
        label='Generate TTS Audio'
        description='Generates text-to-speech audio from the provided text'
    )
    public static List<String> generateAudio(List<String> texts) {
        List<String> audioUrls = new List<String>();
        for (String text : texts) {
            // Each invocation produces one audio URL
            String uid = EncodingUtil.convertToHex(Crypto.generateAesKey(128));
            audioUrls.add('/static/audio/' + uid + '.mp3');
        }
        return audioUrls;
    }
}
