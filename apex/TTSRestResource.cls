/**
 * TTSRestResource.cls
 *
 * Demonstrates Apex REST API patterns:
 * - @RestResource annotation
 * - @HttpGet, @HttpPost, @HttpDelete methods
 * - RestContext for request/response handling
 * - JSON serialization for API responses
 */
@RestResource(urlMapping='/tts/v1/*')
global with sharing class TTSRestResource {

    // ── GET /tts/v1/voices ─────────────────────────────────────────
    @HttpGet
    global static void getVoices() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        try {
            List<TTSController.VoiceInfo> voices = TTSController.getAvailableVoices();
            res.statusCode = 200;
            res.responseBody = Blob.valueOf(JSON.serialize(voices));
        } catch (Exception e) {
            res.statusCode = 500;
            res.responseBody = Blob.valueOf(
                JSON.serialize(new Map<String, String>{ 'error' => e.getMessage() })
            );
        }
    }

    // ── POST /tts/v1/synthesize ────────────────────────────────────
    @HttpPost
    global static void synthesize() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        try {
            TTSController.SynthesizeRequest synthReq =
                (TTSController.SynthesizeRequest) JSON.deserialize(
                    req.requestBody.toString(),
                    TTSController.SynthesizeRequest.class
                );

            TTSController.SynthesizeResponse synthRes = TTSController.synthesize(synthReq);
            res.statusCode = 200;
            res.responseBody = Blob.valueOf(JSON.serialize(synthRes));
        } catch (TTSController.TTSException e) {
            res.statusCode = 400;
            res.responseBody = Blob.valueOf(
                JSON.serialize(new Map<String, String>{ 'error' => e.getMessage() })
            );
        } catch (Exception e) {
            res.statusCode = 500;
            res.responseBody = Blob.valueOf(
                JSON.serialize(new Map<String, String>{ 'error' => e.getMessage() })
            );
        }
    }

    // ── DELETE /tts/v1/history/:id ─────────────────────────────────
    @HttpDelete
    global static void deleteHistory() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');

        String itemId = req.requestURI.substringAfterLast('/');
        try {
            TTSController.deleteHistoryItem(itemId);
            res.statusCode = 200;
            res.responseBody = Blob.valueOf('{"ok":true}');
        } catch (Exception e) {
            res.statusCode = 500;
            res.responseBody = Blob.valueOf(
                JSON.serialize(new Map<String, String>{ 'error' => e.getMessage() })
            );
        }
    }
}
