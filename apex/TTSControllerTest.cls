/**
 * TTSControllerTest.cls
 *
 * Unit tests for TTSController demonstrating Apex test patterns:
 * - @isTest annotation
 * - Test.startTest() / Test.stopTest()
 * - HttpCalloutMock implementation
 * - System.assert methods
 * - Test data factory pattern
 */
@isTest
private class TTSControllerTest {

    // ── Mock HTTP Callout ──────────────────────────────────────────
    private class InworldTTSMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);

            if (req.getEndpoint().contains('/voices')) {
                res.setBody('{"voices":[' +
                    '{"voiceId":"Cedric","displayName":"Cedric"},' +
                    '{"voiceId":"Brian","displayName":"Brian"}' +
                ']}');
            } else if (req.getEndpoint().contains('/voice')) {
                res.setBody('{"audioContent":"' +
                    EncodingUtil.base64Encode(Blob.valueOf('fake-audio')) +
                '"}');
            }
            return res;
        }
    }

    private class OpenAIMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"choices":[{"message":{"content":"This is a test AI response about Apex programming."}}]}');
            return res;
        }
    }

    private class MultiMock implements HttpCalloutMock {
        private Map<String, HttpCalloutMock> mocks = new Map<String, HttpCalloutMock>();

        public void addMock(String endpoint, HttpCalloutMock mock) {
            mocks.put(endpoint, mock);
        }

        public HTTPResponse respond(HTTPRequest req) {
            for (String key : mocks.keySet()) {
                if (req.getEndpoint().contains(key)) {
                    return mocks.get(key).respond(req);
                }
            }
            HttpResponse res = new HttpResponse();
            res.setStatusCode(404);
            return res;
        }
    }

    // ── Test: Voice Listing ────────────────────────────────────────
    @isTest
    static void testGetAvailableVoices() {
        Test.setMock(HttpCalloutMock.class, new InworldTTSMock());

        Test.startTest();
        List<TTSController.VoiceInfo> voices = TTSController.getAvailableVoices();
        Test.stopTest();

        System.assertNotEquals(null, voices, 'Voices list should not be null');
        System.assertEquals(2, voices.size(), 'Should return 2 voices');
    }

    // ── Test: Synthesize ───────────────────────────────────────────
    @isTest
    static void testSynthesize() {
        Test.setMock(HttpCalloutMock.class, new InworldTTSMock());

        TTSController.SynthesizeRequest req = new TTSController.SynthesizeRequest();
        req.text = 'Hello from Apex TTS.';
        req.voiceId = 'Cedric';
        req.ttsEngine = 'inworld';
        req.orientation = 'portrait';
        req.resolution = '1080p';

        Test.startTest();
        TTSController.SynthesizeResponse resp = TTSController.synthesize(req);
        Test.stopTest();

        System.assertNotEquals(null, resp.mp3Url, 'MP3 URL should be set');
        System.assertNotEquals(null, resp.url, 'WAV URL should be set');
    }

    @isTest
    static void testSynthesizeEmptyText() {
        TTSController.SynthesizeRequest req = new TTSController.SynthesizeRequest();
        req.text = '';

        Boolean exceptionThrown = false;
        try {
            TTSController.synthesize(req);
        } catch (TTSController.TTSException e) {
            exceptionThrown = true;
            System.assertEquals('Text is required', e.getMessage());
        }
        System.assert(exceptionThrown, 'Should throw exception for empty text');
    }

    // ── Test: Ask AI ───────────────────────────────────────────────
    @isTest
    static void testAskAI() {
        Test.setMock(HttpCalloutMock.class, new OpenAIMock());

        TTSController.AskAIRequest req = new TTSController.AskAIRequest();
        req.question = 'What is Apex?';
        req.targetChars = 1700;

        Test.startTest();
        TTSController.AskAIResponse resp = TTSController.askAI(req);
        Test.stopTest();

        System.assertNotEquals(null, resp.text, 'AI response text should not be null');
        System.assert(resp.text.length() > 0, 'AI response should have content');
    }

    @isTest
    static void testAskAIWithDuration() {
        Test.setMock(HttpCalloutMock.class, new OpenAIMock());

        TTSController.AskAIRequest req = new TTSController.AskAIRequest();
        req.question = 'Explain governor limits.';
        req.targetDuration = 60;

        Test.startTest();
        TTSController.AskAIResponse resp = TTSController.askAI(req);
        Test.stopTest();

        System.assertNotEquals(null, resp.text);
    }

    @isTest
    static void testAskAIEmptyQuestion() {
        TTSController.AskAIRequest req = new TTSController.AskAIRequest();
        req.question = '';

        Boolean exceptionThrown = false;
        try {
            TTSController.askAI(req);
        } catch (TTSController.TTSException e) {
            exceptionThrown = true;
        }
        System.assert(exceptionThrown, 'Should throw for empty question');
    }

    // ── Test: History ──────────────────────────────────────────────
    @isTest
    static void testGetHistory() {
        Test.startTest();
        List<TTSController.HistoryItem> history = TTSController.getHistory();
        Test.stopTest();

        System.assertNotEquals(null, history);
    }

    @isTest
    static void testDeleteHistoryItem() {
        Test.startTest();
        TTSController.deleteHistoryItem('test-id');
        Test.stopTest();
        // No exception means success
    }

    // ── Test: OCR Delegation ───────────────────────────────────────
    @isTest
    static void testExtractTextFromImage() {
        Boolean exceptionThrown = false;
        try {
            TTSController.extractTextFromImage('base64data', 'test.png');
        } catch (TTSController.TTSException e) {
            exceptionThrown = true;
            System.assert(e.getMessage().contains('Flask runtime'));
        }
        System.assert(exceptionThrown, 'OCR should delegate to Flask');
    }

    // ── Test: VoiceInfo Constructor ────────────────────────────────
    @isTest
    static void testVoiceInfoConstructor() {
        TTSController.VoiceInfo v = new TTSController.VoiceInfo('test-id', 'Test Voice');
        System.assertEquals('test-id', v.id);
        System.assertEquals('Test Voice', v.name);
    }
}
