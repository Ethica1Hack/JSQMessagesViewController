//
//  DemoConversation.swift
//  SwiftExample
//
//  Created by Dan Leonard on 5/11/16.
//  Copyright © 2016 MacMeDan. All rights reserved.
//

import Foundation
#if canImport(JSQMessagesViewController)
import JSQMessagesViewController
#endif

// Create Names to display
let DisplayNameSquires = "Jesse Squires"
let DisplayNameLeonard = "Dan Leonard"
let DisplayNameCook = "Tim Cook"
let DisplayNameJobs = "Steve Jobs"
let DisplayNameWoz = "Steve Wazniak"

// Create Unique IDs for avatars
let AvatarIDLeonard = "053496-4509-288"
let AvatarIDSquires = "053496-4509-289"
let AvatarIdCook = "468-768355-23123"
let AvatarIdJobs = "707-8956784-57"
let AvatarIdWoz = "309-41802-93823"

// INFO: Creating Static Demo Data. This is only for the exsample project to show the framework at work.
var conversationsList = [Conversation]()

var convo = Conversation(firstName: "Steave", lastName: "Jobs", preferredName:  "Stevie", smsNumber: "(987)987-9879", id: "33", latestMessage: "Holy Guacamole, JSQ in swift", isRead: false)

var conversation = [JSQMessage]()

let message: JSQMessage = JSQMessage(senderId: AvatarIdCook, senderDisplayName: DisplayNameCook, date: Date(), text: "What is this Black Majic?")
let message2: JSQMessage = JSQMessage(senderId: AvatarIDSquires, senderDisplayName: DisplayNameSquires, date: Date(), text: "It is simple, elegant, and easy to use. There are super sweet default settings, but you can customize like crazy")
let message3: JSQMessage = JSQMessage(senderId: AvatarIdWoz, senderDisplayName: DisplayNameWoz, date: Date(), text: "It even has data detectors. You can call me tonight. My cell number is 123-456-7890. My website is www.hexedbits.com.")
let message4: JSQMessage = JSQMessage(senderId: AvatarIdJobs, senderDisplayName: DisplayNameJobs, date: Date(), text: "JSQMessagesViewController is nearly an exact replica of the iOS Messages App. And perhaps, better.")
let message5: JSQMessage = JSQMessage(senderId: AvatarIDLeonard, senderDisplayName: DisplayNameLeonard, date: Date(), text: "It is unit-tested, free, open-source, and documented.")

func makeConversation()->[JSQMessage]{
    conversation = [message, message2,message3, message4, message5]
    return conversation
}

func getConversation()->[Conversation]{
    return [convo]
}