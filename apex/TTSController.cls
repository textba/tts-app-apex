/**
 * TTSController.cls
 *
 * Main Apex controller for the Text-to-Speech application.
 * Demonstrates Salesforce Apex class syntax including:
 * - REST callouts to external TTS APIs
 * - JSON serialization/deserialization
 * - Custom exception handling
 * - Governor limit awareness
 *
 * NOTE: This is a demonstration .cls file showing Apex syntax.
 *       The actual runtime is handled by the Python Flask wrapper.
 */
public with sharing class TTSController {

    // ── Constants ──────────────────────────────────────────────────
    private static final String INWORLD_ENDPOINT = 'https://api.inworld.ai/tts/v1/voice';
    private static final String OPENAI_ENDPOINT  = 'https://api.openai.com/v1/chat/completions';
    private static final Integer MAX_CHUNK_SIZE   = 1000;
    private static final Integer MAX_HISTORY      = 50;

    // ── Custom Exception ───────────────────────────────────────────
    public class TTSException extends Exception {}

    // ── Inner Classes / DTOs ───────────────────────────────────────
    public class SynthesizeRequest {
        public String text           { get; set; }
        public String voiceId        { get; set; }
        public String ttsEngine      { get; set; }
        public String orientation    { get; set; }
        public String resolution     { get; set; }
        public Boolean generateVideo { get; set; }
        public String imagePath      { get; set; }
    }

    public class SynthesizeResponse {
        public String url      { get; set; }
        public String mp3Url   { get; set; }
        public String videoUrl { get; set; }
    }

    public class AskAIRequest {
        public String  question       { get; set; }
        public Integer targetChars    { get; set; }
        public Integer targetDuration { get; set; }
    }

    public class AskAIResponse {
        public String text { get; set; }
    }

    public class VoiceInfo {
        public String id   { get; set; }
        public String name { get; set; }

        public VoiceInfo(String id, String name) {
            this.id = id;
            this.name = name;
        }
    }

    public class HistoryItem {
        public String  id          { get; set; }
        public String  question    { get; set; }
        public String  answer      { get; set; }
        public Integer targetChars { get; set; }
    }

    // ── Voice Listing ──────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<VoiceInfo> getAvailableVoices() {
        List<VoiceInfo> voices = new List<VoiceInfo>();

        HttpRequest req = new HttpRequest();
        req.setEndpoint('https://api.inworld.ai/tts/v1/voices');
        req.setMethod('GET');
        req.setHeader('Authorization', 'Basic ' + getInworldKey());
        req.setTimeout(10000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() == 200) {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            List<Object> voiceList = (List<Object>) body.get('voices');
            for (Object v : voiceList) {
                Map<String, Object> vm = (Map<String, Object>) v;
                String vid = (String) vm.get('voiceId');
                String vname = (String) vm.get('displayName');
                if (vid != null && !vid.startsWith('default-')) {
                    voices.add(new VoiceInfo(vid, vname != null ? vname : vid));
                }
            }
            voices.sort();
        }
        return voices;
    }

    // ── TTS Synthesis ──────────────────────────────────────────────
    @AuraEnabled
    public static SynthesizeResponse synthesize(SynthesizeRequest request) {
        if (String.isBlank(request.text)) {
            throw new TTSException('Text is required');
        }

        List<String> chunks = splitIntoChunks(request.text, MAX_CHUNK_SIZE);
        List<String> audioSegments = new List<String>();

        for (String chunk : chunks) {
            String audioContent = callInworldTTS(chunk, request.voiceId);
            audioSegments.add(audioContent);
        }

        SynthesizeResponse resp = new SynthesizeResponse();
        resp.mp3Url = '/static/audio/' + generateUUID() + '.mp3';
        resp.url    = '/static/audio/' + generateUUID() + '.wav';

        if (request.generateVideo == true || String.isNotBlank(request.imagePath)) {
            resp.videoUrl = '/static/audio/' + generateUUID() + '.mp4';
        }

        return resp;
    }

    // ── AI Question Answering ──────────────────────────────────────
    @AuraEnabled
    public static AskAIResponse askAI(AskAIRequest request) {
        if (String.isBlank(request.question)) {
            throw new TTSException('Question is required');
        }

        Integer targetChars = request.targetChars;
        if (request.targetDuration != null && request.targetDuration > 0) {
            targetChars = request.targetDuration * 15;
        }
        if (targetChars == null || targetChars < 200) {
            targetChars = 1700;
        }
        targetChars = Math.min(targetChars, 20000);

        String systemPrompt =
            'You are a helpful assistant. Provide detailed, thorough answers suitable ' +
            'for being read aloud as speech. Your response must be approximately ' +
            targetChars + ' characters long. Elaborate with examples, context, and ' +
            'explanation to reach the target length. Do not use markdown, bullet points, ' +
            'or special formatting.';

        String answer = callOpenAI(systemPrompt, request.question);

        AskAIResponse resp = new AskAIResponse();
        resp.text = answer;
        return resp;
    }

    // ── OCR (Image Text Extraction) ────────────────────────────────
    @AuraEnabled
    public static Map<String, String> extractTextFromImage(String base64Image, String filename) {
        // In a real Salesforce implementation, this would use an external
        // OCR service via Named Credential or a Heroku microservice.
        // Apex does not natively support Tesseract; we delegate to Flask.
        throw new TTSException(
            'OCR is handled by the Python Flask runtime. ' +
            'In production, use a Named Credential to an OCR service.'
        );
    }

    // ── History Management ─────────────────────────────────────────
    @AuraEnabled
    public static List<HistoryItem> getHistory() {
        // In Salesforce, this would query a Custom Object
        // SELECT Id, Question__c, Answer__c, TargetChars__c
        // FROM TTS_History__c
        // ORDER BY CreatedDate DESC
        // LIMIT :MAX_HISTORY
        return new List<HistoryItem>();
    }

    @AuraEnabled
    public static void deleteHistoryItem(String itemId) {
        // DELETE [SELECT Id FROM TTS_History__c WHERE Id = :itemId];
    }

    // ── Code Walkthrough ───────────────────────────────────────────
    @AuraEnabled
    public static Map<String, String> generateCodeWalkthrough(String voiceId, String orientation, String resolution) {
        // Read Apex source for walkthrough
        // In Salesforce, we would query ApexClass metadata:
        //   SELECT Body FROM ApexClass WHERE Name = 'TTSController'

        String systemPrompt =
            'You are narrating a code walkthrough video. The viewer is watching ' +
            'syntax-highlighted Apex code scroll by on screen. Describe what the ' +
            'code does section by section, as if you are presenting it. Be engaging ' +
            'and clear. Do not use markdown or special formatting. Speak naturally ' +
            'as if talking to a Salesforce developer watching the video. Your response ' +
            'should be approximately 3000 characters.';

        String narration = callOpenAI(systemPrompt, 'Narrate this Apex controller code.');

        Map<String, String> result = new Map<String, String>();
        result.put('narration', narration);
        result.put('mp3_url', '/static/audio/walkthrough.mp3');
        result.put('video_url', '/static/audio/walkthrough.mp4');
        return result;
    }

    // ── Private Helpers ────────────────────────────────────────────
    private static String callInworldTTS(String text, String voiceId) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(INWORLD_ENDPOINT);
        req.setMethod('POST');
        req.setHeader('Authorization', 'Basic ' + getInworldKey());
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(60000);

        Map<String, String> payload = new Map<String, String>{
            'text'    => text,
            'voiceId' => voiceId,
            'modelId' => 'inworld-tts-1.5-max'
        };
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new TTSException('Inworld TTS failed: ' + res.getStatusCode());
        }

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        return (String) body.get('audioContent');
    }

    private static String callOpenAI(String systemPrompt, String userMessage) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(OPENAI_ENDPOINT);
        req.setMethod('POST');
        req.setHeader('Authorization', 'Bearer ' + getOpenAIKey());
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(120000);

        Map<String, Object> payload = new Map<String, Object>{
            'model' => 'gpt-4o',
            'messages' => new List<Map<String, String>>{
                new Map<String, String>{ 'role' => 'system', 'content' => systemPrompt },
                new Map<String, String>{ 'role' => 'user',   'content' => userMessage }
            }
        };
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new TTSException('OpenAI request failed: ' + res.getStatusCode());
        }

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        List<Object> choices = (List<Object>) body.get('choices');
        Map<String, Object> first = (Map<String, Object>) choices[0];
        Map<String, Object> message = (Map<String, Object>) first.get('message');
        return (String) message.get('content');
    }

    private static List<String> splitIntoChunks(String text, Integer maxSize) {
        List<String> chunks = new List<String>();
        List<String> sentences = text.split('(?<=[.!?])\\s+');
        String current = '';

        for (String s : sentences) {
            if (current.length() + s.length() > maxSize && current.length() > 0) {
                chunks.add(current.trim());
                current = s + ' ';
            } else {
                current += s + ' ';
            }
        }
        if (String.isNotBlank(current)) {
            chunks.add(current.trim());
        }
        if (chunks.isEmpty()) {
            chunks.add(text);
        }
        return chunks;
    }

    private static String generateUUID() {
        Blob b = Crypto.generateAesKey(128);
        return EncodingUtil.convertToHex(b);
    }

    private static String getInworldKey() {
        // In production, use Custom Metadata or Named Credential
        return System.Label.Inworld_API_Key;
    }

    private static String getOpenAIKey() {
        return System.Label.OpenAI_API_Key;
    }

    private static String getElevenLabsKey() {
        return System.Label.ElevenLabs_API_Key;
    }
}
